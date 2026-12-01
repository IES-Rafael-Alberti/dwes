# Del login propio a `UserDetailsService` en bshipAlong

## Punto de partida y alcance

Partimos de la [guía 15](15-login-jwt-bshipalong.md): el login usa
`CredentialVerifier`, que busca la cuenta y compara el hash con BCrypt. Aquí
mostramos el refactor ya preparado desde el corte `0f3da38` hasta `657865b`.
El comportamiento HTTP y la emisión y validación del JWT no cambian.

Como referencia conceptual puede consultarse la
[guía 07 de seguridad del Battleship original](../03-seguridad/07-seguridad-jwt.md).
Es otro proyecto: allí aparecen RS256, refresh tokens y autorización por roles;
no copies su configuración a bshipAlong. Aquí seguimos con el JWT existente y
**no incorporamos autoridades ni autorización por roles**. Tampoco se incorporan
V7 ni `Board`.

> **Precaución con Flyway:** este corte contiene una variante de V6 con un salto
> final distinto. No la apliques a la base del aula ni sustituyas allí una
> migración ya aplicada hasta cotejar ambas versiones. Para demostrar, usa
> exclusivamente H2 aislado y comprueba el datasource efectivo.

En la copia privada se registraron **107/109 pruebas H2** en los dos cortes; esos
resultados no acreditan una ejecución en el aula. La demostración HTTP siguiente
describe lo esperado: no se afirma que se haya realizado manualmente.

## 1. Qué cambia

Antes, `LoginService` llamaba a `CredentialVerifier`, responsable de buscar al
usuario y comparar su contraseña. Después:

```text
LoginService → AuthenticationManager → DaoAuthenticationProvider
             → AppUserDetailsService → AppUserRepository
             → BCrypt compara la contraseña con el hash almacenado
```

`UserDetailsService` adapta la cuenta de nuestra aplicación al formato que
Spring Security necesita. `DaoAuthenticationProvider` coordina esa búsqueda
y la comprobación de la contraseña. `AuthenticationManager` recibe la petición
de autenticación y devuelve la identidad autenticada o rechaza las credenciales.
El token de autenticación usado en esta llamada **no es el JWT**.

## 2. Ver el cambio exacto, en orden

El código está preparado en el worktree privado
`ud02-api-rest/ud02a-spring-boot/99-profesor/verificacion-battleship/out/guia15-v6-corte-aula`.
Los siguientes comandos se ejecutan **desde ese worktree**; solo muestran el
contenido de los commits, sin modificar archivos. Las rutas `src/...` son
relativas a la raíz del proyecto `bshipAlong`.

### 2.1 Cargar la cuenta

Mostrar el archivo nuevo completo:

```bash
git show 657865b:src/main/java/es/daw2a/bshipalong/security/AppUserDetailsService.java
```

`loadUserByUsername` consulta el repositorio. Una cuenta inexistente o antigua
sin hash produce `UsernameNotFoundException`. Para una cuenta utilizable
devuelve su nombre y hash a Spring Security con una lista vacía de autoridades.
No devuelve la contraseña en claro ni convierte los roles en permisos.

### 2.2 Conectar los componentes

Mostrar el diff de configuración:

```bash
git diff 0f3da38 657865b -- src/main/java/es/daw2a/bshipalong/config/ApiSecurityConfiguration.java
```

Se sustituye el bean de `CredentialVerifier` por un `UserDetailsService` y un
`AuthenticationManager`. El segundo construye un `DaoAuthenticationProvider`,
le proporciona el servicio de cuentas y configura el mismo `PasswordEncoder`
BCrypt. El bean de `LoginService` recibe ahora el manager. La configuración
restante, incluida la cadena de filtros y el decodificador JWT, no cambia.

### 2.3 Delegar la comprobación

```bash
git diff 0f3da38 657865b -- src/main/java/es/daw2a/bshipalong/security/LoginService.java
```

`LoginService` crea un `UsernamePasswordAuthenticationToken` no autenticado y
lo entrega al manager. Si este acepta, emite el JWT usando el nombre devuelto
por la autenticación; si lanza `AuthenticationException`, devuelve
`Optional.empty()`, como antes ante credenciales incorrectas.

### 2.4 Retirar el verificador anterior y revisar las pruebas

```bash
git diff 0f3da38 657865b -- src/main/java/es/daw2a/bshipalong/security/CredentialVerifier.java
git diff 0f3da38 657865b -- src/test/java/es/daw2a/bshipalong/security/CredentialVerifierTest.java
git show 657865b:src/test/java/es/daw2a/bshipalong/security/AppUserDetailsServiceTest.java
git show 657865b:src/test/java/es/daw2a/bshipalong/security/CredentialAuthenticationTest.java
git diff 0f3da38 657865b -- src/test/java/es/daw2a/bshipalong/security/LoginServiceTest.java
```

Se eliminan el verificador y su prueba. Las nuevas pruebas comprueban la carga
del hash sin autoridades y la cadena real manager → proveedor → servicio →
BCrypt, incluyendo contraseña incorrecta, usuario inexistente y cuenta sin hash.
La prueba de `LoginService` simula ahora el manager y comprueba que un rechazo
no emite token.

Para consultar **todo el diff reproducible**, incluidos imports y pruebas, sin
aplicarlo:

```bash
git diff 0f3da38 657865b
```

Estos commits pertenecen al repositorio de la copia privada: no se presupone que
estén disponibles en el repositorio del aula ni se aplica allí este diff.

## 3. Demostración HTTPie sobre H2 aislado

Primero confirma que se está ejecutando el código del refactor y que el
datasource efectivo es `jdbc:h2:mem:bshipalong`, sin perfil `postgres` ni
sobrescrituras externas. La cuenta la crea `DemoAccountRunner` al arrancar con
el perfil `demo`; si ya existe, el runner **no cambia su contraseña**. Con H2
en memoria recién iniciado se parte de una base vacía.

En una terminal Bash, desde la raíz de bshipAlong, prepara una clave aleatoria
y una cuenta ficticia. Introduce una contraseña ficticia cuando `read` espere
la entrada; no aparecerá en pantalla:

```bash
export APP_SECURITY_JWT_SECRET="$(openssl rand -base64 32)"
export APP_DEMO_USERNAME="demo-local"
read -rs APP_DEMO_PASSWORD
export APP_DEMO_PASSWORD
./mvnw spring-boot:run -Dspring-boot.run.profiles=demo
```

Espera a que termine el arranque y el runner haya creado la cuenta. En otra
terminal, solicita la contraseña ficticia sin mostrarla y realiza las peticiones:

```bash
read -rs DEMO_PASSWORD
http --print=h POST :8080/auth/login username=demo-local password=incorrecta
http --print=h GET :8080/auth/me
```

Se espera **401** para el login incorrecto y **401** para `/auth/me` sin
token. El login correcto devuelve **200** y un objeto con `accessToken`.
Para no mostrar el token, captúralo en una variable y extrae el campo con
Python; la respuesta se consume por la tubería, no se imprime:

```bash
TOKEN="$(http --check-status --body POST :8080/auth/login \
  username=demo-local password="$DEMO_PASSWORD" |
  python3 -c 'import json,sys; print(json.load(sys.stdin)["accessToken"])')"
http GET :8080/auth/me "Authorization:Bearer $TOKEN"
unset TOKEN DEMO_PASSWORD
```

Se espera **200** y `{"username":"demo-local"}` en `/auth/me`. Si el login
falla, no continúes con un token vacío: revisa el arranque, la cuenta y el
datasource sin mostrar secretos. La contraseña y el token quedan brevemente en
variables y argumentos de procesos locales; utiliza solo credenciales ficticias
y evita grabaciones o capturas de la terminal. Al finalizar, detén la
aplicación: H2 en memoria pierde sus datos.
