# Login y JWT en `bshipAlong`

En este recorrido añadiremos inicio de sesión a la API de Battleship. Una
persona enviará su nombre y contraseña; si son correctos, recibirá un **token
de acceso**. Después enviará ese token en la cabecera `Authorization` para que
el servidor identifique quién hace la petición.

Trabajamos sobre `bshipAlong`, no sobre el proyecto terminado `battleship`.
Continúa después de la guía 13, con usuarios, roles y migración V5.

Para crear cuentas sin usar el perfil `demo`, continúa después con la
[guía 15a: registro de cuentas y pruebas HTTP](15a-registro-cuentas-bshipalong.md).
La [guía 15b](15b-renovacion-y-logout-bshipalong.md) muestra la ampliación
posterior de renovación y revocación sobre código terminado.

## Qué conseguiremos y qué no

| Petición | Sin credencial | Con token válido |
|---|---|---|
| `POST /auth/login` | Permitida; comprueba usuario y contraseña | Permitida |
| `GET /auth/me` | 401 | Devuelve el nombre del usuario autenticado |
| `GET /api/games` y sus recursos | Permitida en este ejemplo | Permitida |
| Resto de operaciones | 401 | Autenticadas, sin autorización por rol aún |

**Importante:** autenticarse no significa tener permiso sobre cualquier partida.
Todavía **no hemos implementado permisos por rol, propiedad de tableros ni
privacidad multijugador**. Las respuestas actuales pueden mostrar los barcos:
no uses este ejemplo como juego privado real.

Este es un ejemplo de aprendizaje, no una configuración lista para producción:
faltan, entre otras cosas, limitación de intentos de login, política de
renovación y revocación de tokens y revisión de protección de secretos.

## 1. Antes de empezar

1. Abre `bshipAlong` y ejecuta los comandos desde su raíz.
2. Comprueba que existen `AppUser`, `AppUserRepository` y la migración V5.
   No alteres migraciones ya aplicadas. Si ya existe una V6 en tu proyecto,
   detente y consulta al profesor: hay que elegir el siguiente número libre y
   revisar el orden de aplicación.
3. Usa **H2 aislado** para las pruebas y la demostración. Nunca combines las
   cuentas demo con PostgreSQL compartido o producción.
4. No subas `.env`, claves, contraseñas ni tokens a Git; no los muestres en
   capturas, registros ni prompts. La cuenta demo que crearemos solo es para
   una base de pruebas.

**Recorrido de la petición:**

```text
contraseña → verificación BCrypt → emisión de JWT
petición con Bearer → verificación de firma y claims → identidad
```

BCrypt produce un **hash** para comprobar la contraseña; no es cifrado
reversible. Un JWT firmado tampoco cifra su contenido: no introduzcas secretos
ni datos personales innecesarios en él.

## 2. Dependencias

Añade estas dependencias dentro de `<dependencies>` en `pom.xml`, sin eliminar
las que ya existen:

```xml
<dependency>
    <groupId>org.springframework.security</groupId>
    <artifactId>spring-security-crypto</artifactId>
</dependency>
<dependency>
    <groupId>org.springframework.security</groupId>
    <artifactId>spring-security-oauth2-jose</artifactId>
</dependency>
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-oauth2-resource-server</artifactId>
</dependency>
```

El proyecto usa el gestor de dependencias de Spring Boot: aquí no escribimos
versiones para estas bibliotecas. El *resource server* permite validar bearer
JWT en la cadena de filtros de Spring Security.

## 3. Conservar cuentas anteriores: migración y entidad

**Archivo nuevo:** `src/main/resources/db/migration/V6__add_password_hash.sql`

```sql
ALTER TABLE app_user ADD COLUMN password_hash VARCHAR(255);
```

La columna admite `NULL`: una cuenta anterior se conserva, pero no puede
autenticarse hasta que reciba una credencial mediante un procedimiento adecuado.
No asignamos una contraseña conocida a todas las cuentas.

En `src/main/java/es/daw2a/bshipalong/domain/AppUser.java`, añade el campo dentro
de la clase, sin borrar las relaciones ni las anotaciones existentes:

```java
@Column(name = "password_hash")
private String passwordHash;
```

Añade también este método:

```java
public void changePasswordHash(String passwordHash) {
    this.passwordHash = passwordHash;
}
```

`@Getter`, que ya está en la entidad, proporciona `getPasswordHash()`. El método
recibe un **hash ya calculado**; nunca lo llames con la contraseña en claro.
No devuelvas la entidad directamente como respuesta HTTP.

## 4. Verificar la contraseña

Crea el paquete `es.daw2a.bshipalong.security`.

**Archivo:** `src/main/java/es/daw2a/bshipalong/security/CredentialVerifier.java`

```java
package es.daw2a.bshipalong.security;

import es.daw2a.bshipalong.repository.AppUserRepository;
import org.springframework.security.crypto.password.PasswordEncoder;

public class CredentialVerifier {
    private final AppUserRepository users;
    private final PasswordEncoder encoder;
    private final String dummyHash;

    public CredentialVerifier(AppUserRepository users, PasswordEncoder encoder) {
        this.users = users;
        this.encoder = encoder;
        this.dummyHash = encoder.encode("non-login-dummy-value");
    }

    public boolean verify(String username, String password) {
        var user = users.findByUsername(username);
        String storedHash = user.map(account -> account.getPasswordHash()).orElse(null);
        boolean matches = encoder.matches(password, storedHash == null ? dummyHash : storedHash);
        return storedHash != null && matches;
    }
}
```

Cuando la cuenta no existe o no tiene contraseña se usa un hash ficticio para
no omitir por completo el coste de BCrypt. Esto **no demuestra** que el sistema
sea inmune a ataques por diferencia de tiempo. En todos esos casos se rechaza
el login sin revelar si el nombre existe.

## 5. Emitir y verificar un token

Usaremos HS256: el servidor firma y verifica con la misma clave secreta.
La clave se proporcionará por configuración externa; **nunca** se escribe en
el código ni se incluye en el JAR.

**Archivo:** `src/main/java/es/daw2a/bshipalong/security/AccessTokenService.java`

```java
package es.daw2a.bshipalong.security;

import javax.crypto.SecretKey;
import java.time.Instant;
import com.nimbusds.jose.jwk.source.ImmutableSecret;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.*;

public class AccessTokenService {
    private static final String ISSUER = "bshipalong";
    private static final String AUDIENCE = "bshipalong-client";
    private final JwtEncoder encoder;
    private final NimbusJwtDecoder decoder;

    public AccessTokenService(SecretKey key) {
        if (key == null || key.getEncoded() == null || key.getEncoded().length < 32) {
            throw new IllegalArgumentException("JWT key must have at least 256 bits");
        }
        this.encoder = new NimbusJwtEncoder(new ImmutableSecret<>(key));
        this.decoder = NimbusJwtDecoder.withSecretKey(key).macAlgorithm(MacAlgorithm.HS256).build();
        this.decoder.setJwtValidator(JwtValidators.createDefaultWithIssuer(ISSUER));
    }

    public String issue(String username) {
        var now = Instant.now();
        var claims = JwtClaimsSet.builder().issuer(ISSUER).subject(username)
                .audience(java.util.List.of(AUDIENCE))
                .issuedAt(now).expiresAt(now.plusSeconds(900)).build();
        var header = JwsHeader.with(MacAlgorithm.HS256).build();
        return encoder.encode(JwtEncoderParameters.from(header, claims)).getTokenValue();
    }

    public String verify(String token) {
        return decode(token).getSubject();
    }

    public Jwt decode(String token) {
        Jwt jwt = decoder.decode(token);
        if (jwt.getExpiresAt() == null || jwt.getSubject() == null
                || jwt.getSubject().isBlank() || jwt.getAudience() == null
                || !jwt.getAudience().contains(AUDIENCE)) {
            throw new JwtException("Invalid access token claims");
        }
        return jwt;
    }
}
```

El token contiene sujeto, emisor, destinatario, instante de emisión y fecha de
caducidad. Spring Security valida firma y tiempos; además comprobamos destinatario
y que existan sujeto y vencimiento. La validación temporal admite una pequeña
tolerancia de reloj: no interpretes este ejemplo como una medición exacta al
segundo de la expiración.

## 6. Conectar credenciales y token

**Archivo:** `src/main/java/es/daw2a/bshipalong/security/LoginService.java`

```java
package es.daw2a.bshipalong.security;

import java.util.Optional;

public class LoginService {
    private final CredentialVerifier verifier;
    private final AccessTokenService tokens;

    public LoginService(CredentialVerifier verifier, AccessTokenService tokens) {
        this.verifier = verifier;
        this.tokens = tokens;
    }

    public Optional<String> login(String username, String password) {
        return verifier.verify(username, password)
                ? Optional.of(tokens.issue(username)) : Optional.empty();
    }
}
```

El token solo se emite si la verificación tiene éxito. El servicio no asigna
roles ni decide si se puede actuar sobre una partida.

## 7. Crear los endpoints de autenticación

**Archivo:** `src/main/java/es/daw2a/bshipalong/web/AuthController.java`

```java
package es.daw2a.bshipalong.web;

import es.daw2a.bshipalong.security.LoginService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.http.ResponseEntity;
import java.security.Principal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/auth")
public class AuthController {
    public record LoginRequest(@NotBlank String username, @NotBlank String password) {}
    public record LoginResponse(String accessToken, String tokenType) {}

    private final LoginService loginService;

    public AuthController(LoginService loginService) {
        this.loginService = loginService;
    }

    @PostMapping("/login")
    public ResponseEntity<LoginResponse> login(@Valid @RequestBody LoginRequest request) {
        return loginService.login(request.username(), request.password())
                .map(token -> ResponseEntity.ok(new LoginResponse(token, "Bearer")))
                .orElseGet(() -> ResponseEntity.status(401).build());
    }

    @GetMapping("/me")
    public java.util.Map<String, String> me(Principal principal) {
        return java.util.Map.of("username", principal.getName());
    }
}
```

`Principal` representa la identidad que Spring Security ha autenticado. La
respuesta de login contiene el token, no la contraseña ni el hash.

## 8. Configurar Spring Security

**Archivo:** `src/main/java/es/daw2a/bshipalong/config/ApiSecurityConfiguration.java`

```java
package es.daw2a.bshipalong.config;

import es.daw2a.bshipalong.repository.AppUserRepository;
import es.daw2a.bshipalong.security.AccessTokenService;
import es.daw2a.bshipalong.security.CredentialVerifier;
import es.daw2a.bshipalong.security.LoginService;
import java.util.Base64;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.web.SecurityFilterChain;

@Configuration(proxyBeanMethods = false)
public class ApiSecurityConfiguration {
    @Bean
    PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    CredentialVerifier credentialVerifier(AppUserRepository users, PasswordEncoder encoder) {
        return new CredentialVerifier(users, encoder);
    }

    @Bean
    AccessTokenService accessTokenService(@Value("${app.security.jwt.secret}") String secret) {
        byte[] decoded = Base64.getDecoder().decode(secret);
        return new AccessTokenService(new SecretKeySpec(decoded, "HmacSHA256"));
    }

    @Bean
    LoginService loginService(CredentialVerifier verifier, AccessTokenService tokens) {
        return new LoginService(verifier, tokens);
    }

    @Bean
    JwtDecoder jwtDecoder(AccessTokenService tokens) {
        return tokens::decode;
    }

    @Bean
    SecurityFilterChain apiFilterChain(HttpSecurity http) throws Exception {
        return http
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .csrf(csrf -> csrf.disable())
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers(HttpMethod.POST, "/auth/login").permitAll()
                        .requestMatchers(HttpMethod.GET, "/api/games", "/api/games/**").permitAll()
                        .anyRequest().authenticated())
                .oauth2ResourceServer(oauth -> oauth.jwt(Customizer.withDefaults()))
                .build();
    }
}
```

La aplicación **no arranca** si no se proporciona `app.security.jwt.secret`.
Esto evita introducir una clave real por defecto. `STATELESS` indica que no
usaremos la sesión HTTP para conservar la autenticación. Hemos desactivado CSRF
únicamente para este ejemplo de API bearer sin cookies de autenticación; **no
copies esta configuración sin revisarla para MVC/Thymeleaf con sesión**.

## 9. Una cuenta demo controlada

Para probar login necesitamos una cuenta con hash. Crearemos una únicamente si
se activa el perfil `demo` y se proporcionan usuario y contraseña externamente.
Si el usuario ya existe, no se modifica su contraseña.

**Archivo:** `src/main/java/es/daw2a/bshipalong/config/DemoAccountRunner.java`

```java
package es.daw2a.bshipalong.config;

import es.daw2a.bshipalong.domain.AppUser;
import es.daw2a.bshipalong.repository.AppUserRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

@Component
@Profile("demo")
@ConditionalOnProperty(name = "app.demo.username")
public class DemoAccountRunner implements CommandLineRunner {
    private final AppUserRepository users;
    private final PasswordEncoder encoder;
    private final String username;
    private final String password;

    public DemoAccountRunner(AppUserRepository users, PasswordEncoder encoder,
            @Value("${app.demo.username}") String username,
            @Value("${app.demo.password}") String password) {
        this.users = users;
        this.encoder = encoder;
        this.username = username;
        this.password = password;
        if (username.isBlank() || password.isBlank()) {
            throw new IllegalArgumentException("Demo credentials must not be blank");
        }
    }

    @Override
    public void run(String... args) {
        if (users.findByUsername(username).isEmpty()) {
            var account = new AppUser(username);
            account.changePasswordHash(encoder.encode(password));
            users.save(account);
        }
    }
}
```

La cuenta demo **no tiene un rol asignado automáticamente**. Todavía no estamos
comprobando autorización por roles. El runner escribe en la BD activa: comprobar
H2 aislado antes de ejecutarlo. Nunca activar `demo` en una base compartida.

## 10. Prueba HTTP con filtros reales

Para pruebas, crea `src/test/resources/application.properties` si no existe.
Si ya existe, **añade** la propiedad sin eliminar las demás:

```properties
# Clave exclusivamente ficticia para tests. Nunca se usa en despliegues.
app.security.jwt.secret=dGVzdC1vbmx5LWtleS0zMi1ieXRlcy1taW5pbXVtISE=
```

Esta clave pública de ejemplo solo sirve para la suite de pruebas: no la uses
al arrancar la aplicación para una demostración o un despliegue.

**Archivo:** `src/test/java/es/daw2a/bshipalong/web/LoginHttpIntegrationTest.java`

```java
package es.daw2a.bshipalong.web;

import es.daw2a.bshipalong.domain.AppUser;
import es.daw2a.bshipalong.repository.AppUserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@Transactional
class LoginHttpIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired AppUserRepository users;
    @Autowired PasswordEncoder encoder;
    @Autowired ObjectMapper mapper;

    @Test
    void loginAndBearerAuthenticationUseTheRealSecurityChain() throws Exception {
        var user = new AppUser("login-http-test");
        user.changePasswordHash(encoder.encode("fictional-password"));
        users.saveAndFlush(user);

        mvc.perform(get("/auth/me")).andExpect(status().isUnauthorized());
        mvc.perform(post("/auth/login").contentType("application/json")
                        .content("{\"username\":\"login-http-test\",\"password\":\"wrong\"}"))
                .andExpect(status().isUnauthorized());
        var response = mvc.perform(post("/auth/login").contentType("application/json")
                        .content("{\"username\":\"login-http-test\",\"password\":\"fictional-password\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.tokenType").value("Bearer"))
                .andExpect(jsonPath("$.password").doesNotExist())
                .andReturn().getResponse().getContentAsString();
        String token = mapper.readTree(response).get("accessToken").asText();
        mvc.perform(get("/auth/me").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.username").value("login-http-test"));
        mvc.perform(get("/auth/me").header("Authorization", "Bearer " + token + "x"))
                .andExpect(status().isUnauthorized());
    }
}
```

Ahora comprobaremos también que la migración conserva una cuenta antigua.

**Archivo:** `src/test/java/es/daw2a/bshipalong/repository/CredentialMigrationTest.java`

```java
package es.daw2a.bshipalong.repository;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import java.sql.DriverManager;
import static org.assertj.core.api.Assertions.assertThat;

class CredentialMigrationTest {
    @Test
    void migrationPreservesExistingAccountsWithoutInventingPasswords() throws Exception {
        String url = "jdbc:h2:mem:credentialMigration;DB_CLOSE_DELAY=-1";
        Flyway.configure().dataSource(url, "sa", "").target("5").load().migrate();
        try (var connection = DriverManager.getConnection(url, "sa", "");
             var statement = connection.createStatement()) {
            statement.executeUpdate("insert into app_user(username) values ('legacy')");
        }
        Flyway.configure().dataSource(url, "sa", "").load().migrate();
        try (var connection = DriverManager.getConnection(url, "sa", "");
             var statement = connection.createStatement();
             var result = statement.executeQuery("select username, password_hash from app_user")) {
            assertThat(result.next()).isTrue();
            assertThat(result.getString("username")).isEqualTo("legacy");
            assertThat(result.getString("password_hash")).isNull();
            assertThat(result.next()).isFalse();
        }
    }
}
```

La prueba construye una H2 aislada hasta V5, inserta una cuenta y aplica V6.
No borra ni migra la base de datos de desarrollo.

También vamos a verificar qué ocurre con una firma o unos datos del token que no
son válidos.

**Archivo:** `src/test/java/es/daw2a/bshipalong/security/AccessTokenServiceTest.java`

```java
package es.daw2a.bshipalong.security;

import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;
import java.time.Instant;
import java.util.List;
import com.nimbusds.jose.jwk.source.ImmutableSecret;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.*;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class AccessTokenServiceTest {
    @Test
    void signedTokenIdentifiesItsSubject() throws Exception {
        var generator = KeyGenerator.getInstance("HmacSHA256");
        generator.init(256);
        var service = new AccessTokenService(generator.generateKey());
        String token = service.issue("demo");
        assertThat(service.verify(token)).isEqualTo("demo");
    }

    @Test
    void rejectsTokensWithWrongSignatureIssuerAudienceOrExpiration() throws Exception {
        var generator = KeyGenerator.getInstance("HmacSHA256");
        generator.init(256);
        SecretKey key = generator.generateKey();
        var service = new AccessTokenService(key);
        var now = Instant.now();
        assertThatThrownBy(() -> service.verify(token(generator.generateKey(), "bshipalong",
                "bshipalong-client", now.plusSeconds(900)))).isInstanceOf(JwtException.class);
        assertThatThrownBy(() -> service.verify(token(key, "another-issuer",
                "bshipalong-client", now.plusSeconds(900)))).isInstanceOf(JwtException.class);
        assertThatThrownBy(() -> service.verify(token(key, "bshipalong",
                "another-audience", now.plusSeconds(900)))).isInstanceOf(JwtException.class);
        assertThatThrownBy(() -> service.verify(token(key, "bshipalong",
                "bshipalong-client", now.minusSeconds(120)))).isInstanceOf(JwtException.class);
        assertThatThrownBy(() -> service.verify(service.issue("demo") + "x"))
                .isInstanceOf(JwtException.class);
    }

    @Test
    void rejectsKeysThatAreTooShort() {
        assertThatThrownBy(() -> new AccessTokenService(
                new SecretKeySpec(new byte[16], "HmacSHA256")))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void rejectsTokenWithoutAudience() throws Exception {
        var generator = KeyGenerator.getInstance("HmacSHA256");
        generator.init(256);
        SecretKey key = generator.generateKey();
        var encoder = new NimbusJwtEncoder(new ImmutableSecret<>(key));
        var claims = JwtClaimsSet.builder().issuer("bshipalong").subject("demo")
                .expiresAt(Instant.now().plusSeconds(900)).build();
        String token = encoder.encode(JwtEncoderParameters.from(
                JwsHeader.with(MacAlgorithm.HS256).build(), claims)).getTokenValue();
        assertThatThrownBy(() -> new AccessTokenService(key).verify(token))
                .isInstanceOf(JwtException.class);
    }

    private String token(SecretKey key, String issuer, String audience, Instant expiry) {
        var encoder = new NimbusJwtEncoder(new ImmutableSecret<>(key));
        var claims = JwtClaimsSet.builder().issuer(issuer).subject("demo")
                .audience(List.of(audience)).expiresAt(expiry).build();
        return encoder.encode(JwtEncoderParameters.from(
                JwsHeader.with(MacAlgorithm.HS256).build(), claims)).getTokenValue();
    }
}
```

Ejecuta desde la raíz de `bshipAlong`:

```bash
./mvnw -Dtest=CredentialMigrationTest,AccessTokenServiceTest,LoginHttpIntegrationTest test
```

La prueba crea una cuenta ficticia en H2, obtiene un token mediante el login y
lo envía a la cadena real. La transacción de prueba revierte sus datos.

## 11. Adaptar las pruebas anteriores

Al activar seguridad, las pruebas HTTP anteriores que crean, modifican o cancelan
partidas recibirán **401** si no envían credenciales. No desactives los filtros
globalmente ni interpretes ese 401 como un error de las reglas del juego.

En las clases de integración que envían peticiones de escritura
(`GameHttpIntegrationTest`, `GameErrorsIntegrationTest`, `GameRulesHttpTest`,
`GamePaginationHttpTest` y `ShipUpdateHttpTest`), inyecta:

```java
@Autowired es.daw2a.bshipalong.security.AccessTokenService tokens;
```

Añade a **cada** `post`, `put`, `patch` o `delete` de esas pruebas la cabecera:

```java
.header("Authorization", "Bearer " + tokens.issue("regression"))
```

Por ejemplo:

```java
mvc.perform(post("/api/games")
        .header("Authorization", "Bearer " + tokens.issue("regression"))
        .contentType("application/json")
        .content("{\"boardSize\":8}"))
    .andExpect(status().isCreated());
```

En `GamePaginationHttpTest`, recuerda también el `delete` escrito con su nombre
de clase completo. Mantén las aserciones originales. Esos tokens se emiten
directamente para las regresiones; la prueba de § 10, en cambio, verifica la
emisión mediante login. En ambos casos los filtros están activos.

```bash
./mvnw test
```

El número de pruebas puede variar según el punto de cada proyecto. Si alguna
falla, lee el primer fallo y comprueba que se haya añadido la cabecera a la
petición correspondiente. No borres pruebas ni desactives seguridad para obtener
un resultado verde.

## 12. Comprobación manual opcional

Si ya tienes la aplicación arrancada y tu versión incluye `POST /auth/register`,
puedes [crear una cuenta y probar el login con Insomnia o HTTPie](../recursos/login-jwt/httpie.md)
sin cambiar de perfil. El mismo recurso incluye una carga de datos opcional en
H2. Los pasos de abajo conservan la alternativa con `DemoAccountRunner`.

Hazla **solo si el profesor confirma que el datasource activo es H2 aislado**.
Los comandos siguientes son para una terminal Bash o Zsh de Linux con OpenSSL.
No actives `postgres`; comprueba también que ninguna configuración externa
sobrescriba el datasource. No ejecutes estos comandos delante del grupo con
credenciales reales.

En una terminal, crea una clave aleatoria de demostración y proporciona una
cuenta ficticia. No compartas ni muestres los valores:

```bash
export APP_SECURITY_JWT_SECRET="$(openssl rand -base64 32)"
export APP_DEMO_USERNAME="demo-local"
read -rs APP_DEMO_PASSWORD
export APP_DEMO_PASSWORD
./mvnw spring-boot:run -Dspring-boot.run.profiles=demo
```

Al ejecutar `read`, escribe una contraseña ficticia y pulsa Intro: no aparece en
pantalla. Espera a que termine el arranque y se haya creado la cuenta demo; el
mensaje `Started` puede aparecer antes de que termine el runner. En **otra
terminal**, este pequeño cliente Python pide esa contraseña
sin mostrarla, hace login y utiliza el token sin imprimirlo:

```bash
python3 - <<'PY'
import getpass
import json
from urllib.request import Request, urlopen
from urllib.error import HTTPError

base = "http://localhost:8080"
try:
    urlopen(base + "/auth/me")
except HTTPError as error:
    print("Sin token:", error.code)  # 401

password = getpass.getpass("Contraseña demo: ")
body = json.dumps({"username": "demo-local", "password": password}).encode()
request = Request(base + "/auth/login", data=body,
                  headers={"Content-Type": "application/json"}, method="POST")
with urlopen(request) as response:
    token = json.load(response)["accessToken"]

request = Request(base + "/auth/me",
                  headers={"Authorization": "Bearer " + token})
with urlopen(request) as response:
    print("Con token:", response.status, json.load(response))
PY
```

Debe verse `401` sin token y `200` con la identidad demo. El cliente es una
alternativa a construir las mismas peticiones con HTTPie o Insomnia; en esas
herramientas evita mostrar la respuesta con token en una pantalla compartida.
No pegues el token ni la contraseña en capturas o conversaciones. Al terminar,
detén la aplicación; H2 en memoria pierde sus datos.

Si la cuenta ya existía, el runner **no cambia su contraseña**. Si falla el
arranque, comprueba que la clave sea Base64 válida de al menos 32 bytes y que
ambas variables demo estén disponibles en el proceso, sin imprimirlas.

## 13. Antes de continuar

- ¿Por qué no se guarda una contraseña en claro ni se introduce en el JWT?
- ¿Qué se comprueba al recibir un bearer y qué significa un 401?
- ¿Por qué un token válido no demuestra que seamos dueños de un tablero?
- ¿Por qué no basta con ocultar el botón de editar al rival?

La siguiente etapa añadirá autorización. Cuando exista multijugador tendremos
que verificar el vínculo del usuario con la partida y el tablero, y permitir
disparar al tablero rival según las reglas **sin permitir editar sus barcos
ni revelar su flota**. Esa protección todavía no está implementada aquí.
