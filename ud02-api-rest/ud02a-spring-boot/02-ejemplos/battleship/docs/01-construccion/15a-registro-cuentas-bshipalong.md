# Registro de cuentas en `bshipAlong`

> **Corte histórico.** Para ejecutar la API publicada, usa el
> [README de bshipAlong](https://github.com/IES-Rafael-Alberti/bshipAlong).

Después de la [guía 15](15-login-jwt-bshipalong.md), `POST /auth/register`
permite crear una cuenta y después iniciar sesión. Trabaja sobre
`bshipAlong`, no sobre `battleship`. El registro no devuelve un token.

En `aula/seguridad-07`, el servidor asigna **`PLAYER`** al crear la
cuenta. El cliente no elige el rol. Un `PLAYER` puede iniciar sesión,
pero no cancelar una partida: esa operación queda reservada a `ADMIN`.
Para probar ambas cuentas y el cierre de sesión, consulta el
[recorrido con HTTPie e Insomnia](../recursos/login-jwt/httpie.md).

Los fragmentos de construcción de los apartados siguientes corresponden
al corte inicial de la 15a: allí el alta aún no asignaba roles y la
longitud mínima era ocho. Para el corte `aula/seguridad-07` usa el código
de su rama y los ejemplos actualizados del recorrido enlazado.

Los comandos y las rutas de código siguientes parten de la raíz del proyecto
`bshipAlong`. El código y las pruebas ya están en el proyecto de referencia:
si los tienes, revísalos y ejecútalos, sin crear clases duplicadas. Necesitas
Java 25 y las dependencias de la guía 15, además de validación y JPA.

## 1. Contrato y datos existentes

| Petición | Resultado |
|---|---|
| JSON válido con nombre disponible | 201 y `{"username":"..."}` |
| Nombre ya existente | 409; no se cambia la contraseña anterior |
| Datos inválidos o JSON mal formado | 400 |

`username` no puede estar vacío o contener solo espacios y admite hasta 80
caracteres. `password` tampoco puede estar vacío o contener solo espacios,
debe tener al menos 8 caracteres y no superar **72 bytes UTF-8**. Este último
límite se comprueba en el servicio por BCrypt: caracteres y bytes no son lo
mismo. No se recortan espacios ni se cambia el uso de mayúsculas; se guarda
el nombre recibido. La igualdad y unicidad dependen de la base de datos.

La respuesta correcta solo contiene el nombre, nunca la contraseña, su hash
ni el token. Los errores siguen `ErrorPayload`: el manejador existente
`src/main/java/es/daw2a/bshipalong/web/GlobalExceptionHandler.java` convierte
la validación, entrada malformada y `IllegalArgumentException` en 400, e
`IllegalStateException` en 409. No incluyas valores recibidos en los errores.

Comprueba también `AppUser` y `AppUserRepository` en `domain/` y `repository/`.
La migración `src/main/resources/db/migration/V5__create_user_profile_role.sql`
ya define `uk_app_user_username` como restricción única; V6 añade el hash.
No modifiques migraciones ya aplicadas.

## 2. Servicio: codificar y guardar

Crea `src/main/java/es/daw2a/bshipalong/security/RegistrationService.java`
si aún no existe. Este es el servicio completo del proyecto:

```java
package es.daw2a.bshipalong.security;

import es.daw2a.bshipalong.domain.AppUser;
import es.daw2a.bshipalong.repository.AppUserRepository;
import java.nio.charset.StandardCharsets;
import java.sql.SQLException;
import java.util.Locale;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

@Service
public class RegistrationService {
    private final AppUserRepository users;
    private final PasswordEncoder encoder;

    public RegistrationService(AppUserRepository users, PasswordEncoder encoder) {
        this.users = users;
        this.encoder = encoder;
    }

    public void register(String username, String password) {
        if (password.getBytes(StandardCharsets.UTF_8).length > 72) {
            throw new IllegalArgumentException("Password exceeds 72 UTF-8 bytes");
        }
        var user = new AppUser(username);
        user.changePasswordHash(encoder.encode(password));
        try {
            // The database constraint also resolves simultaneous registrations.
            users.saveAndFlush(user);
        } catch (DataIntegrityViolationException ex) {
            for (Throwable cause = ex; cause != null; cause = cause.getCause()) {
                if (cause instanceof SQLException sql && isUsernameViolation(sql)) {
                    throw new IllegalStateException("Username already exists");
                }
            }
            throw ex;
        }
    }

    private boolean isUsernameViolation(SQLException sql) {
        if (!"23505".equals(sql.getSQLState()) || sql.getMessage() == null) {
            return false;
        }
        String message = sql.getMessage().toLowerCase(Locale.ROOT);
        int start = message.indexOf('"');
        int end = start < 0 ? -1 : message.indexOf('"', start + 1);
        if (end < 0) {
            return false;
        }
        String constraint = message.substring(start + 1, end);
        // H2 includes an index suffix; PostgreSQL reports the constraint name.
        return constraint.matches("(?:[a-z0-9_-]+\\.)?uk_app_user_username(?:\\s+index\\s.*)?");
    }
}
```

La comprobación previa de si existe el nombre no evita una carrera: dos
peticiones podrían leer que está libre. La restricción única de la base de
datos decide; `saveAndFlush` fuerza la escritura para detectar el conflicto.
El servicio traduce únicamente el error SQL de unicidad que identifica esa
restricción; los demás errores de integridad se propagan, no se presentan
como duplicados. Esta identificación depende también del mensaje del
controlador de base de datos: las pruebas de este recorrido usan H2, no
demuestran el comportamiento en PostgreSQL.

## 3. Conectar controlador y seguridad

En `src/main/java/es/daw2a/bshipalong/web/AuthController.java`, conserva login
y `/me`. Añade `import es.daw2a.bshipalong.security.RegistrationService;` e
inyecta el servicio junto al `LoginService` existente. El controlador ya usa
`@RestController`, `@RequestMapping("/auth")`, `@Valid`, `@NotBlank`,
`@Size`, `@RequestBody`, `@PostMapping` y `ResponseEntity`.

```java
public record RegistrationRequest(@NotBlank @Size(max = 80) String username,
                                  @NotBlank @Size(min = 8) String password) {}
public record RegistrationResponse(String username) {}

private final LoginService loginService;
private final RegistrationService registrationService;

public AuthController(LoginService loginService, RegistrationService registrationService) {
    this.loginService = loginService;
    this.registrationService = registrationService;
}

@PostMapping("/register")
public ResponseEntity<RegistrationResponse> register(@Valid @RequestBody RegistrationRequest request) {
    registrationService.register(request.username(), request.password());
    return ResponseEntity.status(201).body(new RegistrationResponse(request.username()));
}
```

En `src/main/java/es/daw2a/bshipalong/config/ApiSecurityConfiguration.java`,
mantén el bean `PasswordEncoder` con `new BCryptPasswordEncoder()` de la guía
15 y permite ambos POST **antes** de `anyRequest()`:

```java
.requestMatchers(HttpMethod.POST, "/auth/login", "/auth/register").permitAll()
```

El servicio recibe ese mismo encoder por inyección; login verifica con él.
`permitAll` permite el registro sin autenticación en todos los perfiles, no
garantiza que sea seguro exponerlo públicamente en producción. La guía 15
explica las limitaciones de seguridad. No modifiques `DemoAccountRunner`:
sigue activo solo en `demo` y conserva sus cuentas de demostración.

## 4. Pruebas HTTP

La fuente completa, con imports y configuración reproducible, está en
`src/test/java/es/daw2a/bshipalong/web/RegistrationHttpIntegrationTest.java`.
Si partes del proyecto anterior a este paso, copia esa clase desde la copia de
referencia del proyecto a la misma ruta de tu proyecto; no la dupliques si ya
existe. Usa `@SpringBootTest` con H2 en memoria y perfil activo vacío, y
`@AutoConfigureMockMvc`. Las pruebas de `aula/seguridad-07` comprueban:

1. Registro anónimo con espacios conservados, hash distinto de la contraseña
   y verificado por el encoder, login y acceso a `/auth/me` con Bearer.
2. Duplicado 409 sin sustituir el hash previo ni devolver contraseña.
3. Dos peticiones simultáneas coordinadas con `CountDownLatch`: un 201 y un
   409. No depende de que una comprobación previa gane la carrera.
4. Cuerpo vacío, nombre en blanco o demasiado largo, contraseña corta o de
   más de 72 bytes, campo ausente y JSON mal formado: 400 sin credenciales,
   hash ni token en la respuesta.
5. Se acepta una contraseña de exactamente 72 bytes UTF-8.
6. Un fallo de integridad ajeno a la unicidad del nombre no se traduce a 409.

El primer caso comprueba también que el alta no concede privilegios de
administración y que la cuenta obtiene 403 si intenta cancelar una partida.

Desde la raíz de `bshipAlong`, ejecuta:

```bash
./mvnw -Dtest=RegistrationHttpIntegrationTest clean test
```

El resultado esperado es `Tests run: 6, Failures: 0, Errors: 0, Skipped: 0`.
La prueba usa una base H2 aislada; no acredita PostgreSQL ni una configuración
de producción.

## 5. Comprobación manual local

Arranca la aplicación con tu configuración de desarrollo (H2 o PostgreSQL
de pruebas), sin necesidad de activar `demo`, y configura
`APP_SECURITY_JWT_SECRET` como indica la guía 15. En otra
terminal, usa un nombre nuevo y una contraseña **desechable**, solo para esta
prueba. No publiques credenciales ni tokens; el ejemplo no requiere pegar un
token en el documento. Tras reiniciar H2 en memoria, los datos se pierden.

```bash
# 201: primera creación
curl -i -X POST http://localhost:8080/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"username":"alumna-local","password":"prueba-local-123"}'

# 409: mismo nombre
curl -i -X POST http://localhost:8080/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"username":"alumna-local","password":"otra-clave-123"}'

# 400: contraseña demasiado corta
curl -i -X POST http://localhost:8080/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"username":"otra-local","password":"corta"}'

# 200: la primera contraseña sigue funcionando; la respuesta contiene un token
curl -s -o /dev/null -w 'HTTP %{http_code}\n' \
  -X POST http://localhost:8080/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"username":"alumna-local","password":"prueba-local-123"}'
```

Si el primer registro devuelve 409, escoge otro nombre y úsalo en las tres
peticiones correspondientes. Para usar el token, sigue los ejemplos de
[Insomnia y HTTPie](../recursos/login-jwt/httpie.md).
