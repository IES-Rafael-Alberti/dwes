# FAQ de bshipAlong: CORS, JWT y roles

**Tres preguntas distintas:** CORS decide qué llamadas entre orígenes permite el navegador; el JWT identifica al usuario; la autorización decide qué puede hacer ese usuario. Los ejemplos corresponden al [corte `cf09a6f` de bshipAlong](https://github.com/IES-Rafael-Alberti/bshipAlong/tree/cf09a6f).

## CORS y el cliente web

### ¿Qué es CORS y por qué se configura en el servidor?

CORS permite a la API indicar al navegador qué otros orígenes pueden acceder a sus respuestas desde JavaScript. Un origen combina **protocolo, host y puerto**. `http://localhost:5173` y `http://localhost:8080` son orígenes distintos.

Antes de enviar un `PATCH` con la cabecera `Authorization` a otro origen, el navegador envía un `OPTIONS` (*preflight*): pregunta si la API admite ese origen, ese método y esa cabecera. La API responde según su política. Si el preflight no se autoriza, el navegador no envía el `PATCH`. El frontend no puede concederse ese permiso a sí mismo.

### ¿React o Angular pueden compartir origen con la API?

Sí. Importan las URL que ve el navegador, no dónde se ejecuta cada proceso. Si la página se sirve en `https://barcos.example/` y llama a `/api/games`, ambas peticiones tienen el mismo origen. Un proxy inverso puede servir el frontend y reenviar `/api/` a Spring Boot en otra máquina o puerto. En ese caso no se necesita CORS para esa comunicación.

En cambio, si la página de desarrollo en `http://localhost:5173` llama directamente a `http://localhost:8080/api/games`, sí hay dos orígenes.

### ¿Qué hacen `@Qualifier` y `.cors(cors -> cors.configurationSource(corsSource))`?

En [`ApiSecurityConfiguration`](https://github.com/IES-Rafael-Alberti/bshipAlong/blob/cf09a6f/src/main/java/es/daw2a/bshipalong/config/ApiSecurityConfiguration.java#L63-L88) ocurren dos cosas:

1. `@Qualifier("corsConfigurationSource")` identifica qué bean inyectar entre los candidatos del tipo `CorsConfigurationSource`. `corsSource` es el nombre local del parámetro.
2. `.cors(cors -> cors.configurationSource(corsSource))` indica a la cadena de seguridad qué política usar. Esa política se aplica a `/api/**` y `/auth/**` y permite un origen concreto y las cabeceras `Authorization` y `Content-Type`.

### Si es configurable, ¿por qué aparece `http://localhost:5173`?

Es el **valor por defecto** de [`application.yaml`](https://github.com/IES-Rafael-Alberti/bshipAlong/blob/cf09a6f/src/main/resources/application.yaml#L18-L22), no un literal fijado en el método Java. `@Value("${app.cors.allowed-origin}")` recibe el valor efectivo al arrancar. Si IntelliJ muestra el valor resuelto en el editor, eso no cambia el código fuente.

Si el frontend usa `http://localhost:3000`, se puede arrancar la API con `APP_CORS_ALLOWEDORIGIN=http://localhost:3000` en su entorno. Ese origen **reemplaza** al predeterminado; no se añade como segundo origen.

## Identidad y permisos

### ¿`hasRole("ADMIN")` lee un rol del JWT?

No en este proyecto. [`AccessTokenService`](https://github.com/IES-Rafael-Alberti/bshipAlong/blob/cf09a6f/src/main/java/es/daw2a/bshipalong/security/AccessTokenService.java#L30-L37) emite un JWT con el nombre de usuario en `sub`, pero sin roles. [`JwtAuthFilter`](https://github.com/IES-Rafael-Alberti/bshipAlong/blob/cf09a6f/src/main/java/es/daw2a/bshipalong/security/JwtAuthFilter.java#L54-L75) valida el token, carga la cuenta y sus roles de la base de datos, convierte `ADMIN` en `ROLE_ADMIN` y guarda la autenticación en el contexto de seguridad de la petición. Después, `hasRole("ADMIN")` busca `ROLE_ADMIN` entre esas autoridades: no vuelve a leer el JWT.

Si se retira `ADMIN` pero la cuenta sigue activa, el token puede seguir siendo válido. En la siguiente petición ya no habrá `ROLE_ADMIN`: una ruta que lo exige responderá `403`. Un token inválido o caducado se rechaza con `401`.

### ¿Si CORS permite el `PATCH`, puedo editar el barco del otro jugador?

No. Que el navegador pueda enviar la petición no significa que la API la autorice. El servidor aún debe identificar al usuario y comprobar que puede modificar el recurso. **Rol y propiedad no son lo mismo:** dos usuarios con el mismo rol pueden tener permisos distintos sobre un barco concreto.

## Fundamentos de seguridad

### ¿Autenticación y autorización son lo mismo?

No. La autenticación responde **«¿quién eres?»**; la autorización, **«¿puedes hacer esto sobre este recurso?»**. Como regla general, `401` indica que falta una autenticación válida; `403`, que la petición se ha entendido, pero no se permite. Un `403` por sí solo no dice qué regla falló.

### ¿Un JWT firmado es secreto?

No. La firma de un JWT firmado permite detectar alteraciones y verificar que lo emitió quien posee la clave de firma, pero no cifra su contenido. No se deben incluir contraseñas ni secretos en sus datos. Y el token completo sigue siendo una credencial: no debe aparecer en informes, capturas ni registros.

### ¿CORS y CSRF resuelven el mismo problema?

No. CORS regula el acceso entre orígenes desde el navegador. CSRF trata de evitar que otro sitio provoque una operación aprovechando credenciales que el navegador envía automáticamente, como una cookie de sesión. Si se pasa de un Bearer que el cliente añade explícitamente a autenticación por cookies, hay que revisar la protección frente a CSRF; una política CORS no la sustituye.

## Decisiones de bshipAlong

### ¿Sin sesión HTTP significa que no se consulta la base de datos?

No. Significa que la API no recupera la identidad de una sesión HTTP entre peticiones. En este corte, el filtro verifica el Bearer y consulta la cuenta y sus roles en cada petición autenticada. Así un cambio de rol se refleja en la siguiente petición, a cambio de una consulta adicional.

### ¿Cómo se guardan las contraseñas?

El proyecto usa BCrypt: guarda un **hash**, no la contraseña ni una copia que pueda descifrarse. Al iniciar sesión se comprueba la contraseña presentada contra el hash guardado. Un hash de contraseña y la firma de un JWT resuelven problemas distintos.

### ¿Qué hace realmente el cierre de sesión?

En `cf09a6f`, [`AuthController`](https://github.com/IES-Rafael-Alberti/bshipAlong/blob/cf09a6f/src/main/java/es/daw2a/bshipalong/web/AuthController.java#L51-L60) revoca el JWT presentado. [`AccessTokenService`](https://github.com/IES-Rafael-Alberti/bshipAlong/blob/cf09a6f/src/main/java/es/daw2a/bshipalong/security/AccessTokenService.java) recuerda su identificador (`jti`) hasta que caduca, **en memoria del proceso**. Si la aplicación se reinicia, pierde ese registro; si hay varias instancias, no lo comparten. Borrar el token del cliente y revocarlo en el servidor son acciones distintas.

## Alternativas no aplicadas en este corte

### ¿Y si metiéramos los roles dentro del JWT?

La API podría decidir ciertos permisos sin consultar los roles en cada petición, si confía en el emisor y valida el token. A cambio, un token ya emitido puede conservar un rol retirado hasta que caduque, salvo que se consulte algún estado adicional. Tampoco sustituye la comprobación de propiedad de un barco.

### ¿Y si usáramos una sesión con cookie en lugar de un Bearer?

El navegador enviaría un identificador de sesión y el servidor recuperaría la identidad asociada. Esto permite invalidar la sesión en el servidor y encaja bien si frontend y API se sirven bajo el mismo origen. A cambio, hay que gestionar las sesiones, compartirlas si hay varias instancias y proteger las operaciones frente a CSRF.

### ¿Cómo se podría conservar la revocación tras un reinicio?

Una opción es guardar los `jti` revocados y su caducidad en un almacén persistente y compartido. Así todas las instancias pueden rechazar el mismo token. El coste es una consulta adicional y una dependencia que hay que mantener. Otra opción es usar tokens de acceso de vida corta sin revocación individual: es más simple, pero el token sigue siendo válido hasta que caduca.

### ¿Se puede delegar el inicio de sesión?

Sí. Un proveedor de identidad mediante OpenID Connect puede encargarse de autenticar a los usuarios y aplicar funciones como el inicio de sesión único o el segundo factor. La API sigue siendo responsable de validar el token de acceso y decidir, por ejemplo, si el usuario puede modificar ese barco. Se reduce el trabajo sobre credenciales propias, pero se añade una integración y una dependencia externa.

## HTTPS y despliegue

### ¿Puede Nginx gestionar el HTTPS sin que la aplicación tenga su propio certificado?

Sí, si basta con cifrar el tramo público. El navegador abre una conexión HTTPS con Nginx, que presenta el certificado público y termina TLS. Nginx reenvía la petición a la aplicación por una conexión distinta; la respuesta vuelve por los mismos dos tramos. El HTTPS público no cifra automáticamente el tramo interno.

### ¿Cuándo conviene usar HTTPS también entre Nginx y la aplicación?

Si ambos están en la misma máquina y el backend solo escucha en `127.0.0.1`, HTTP interno suele ser suficiente, siempre que los procesos locales formen parte del entorno de confianza. Si la conexión atraviesa una red compartida o no confiable, usa TLS también en ese tramo y configura el proxy para verificar el certificado y la identidad del backend. En ambos casos, evita exponer el puerto del backend de forma que se pueda omitir el proxy.

### ¿HTTPS sustituye a CORS o a la autorización?

No. HTTPS protege los datos **en tránsito**. CORS regula lo que el navegador permite entre orígenes, y la autorización decide qué puede hacer cada usuario. Son controles distintos. La terminación TLS en Nginx es una opción de despliegue futuro, no una característica verificada de la v1 docente.

**Para ampliar:** [fundamentos de identidad, JWT y CORS](01-identidad-autorizacion-jwt-y-cors.md) y [práctica de autorización por propietario](../../03-ejercicios/practica-bshipalong-autorizacion.md). Para ver el preflight permitido y el rechazado, consulta [`CorsHttpTest`](https://github.com/IES-Rafael-Alberti/bshipAlong/blob/cf09a6f/src/test/java/es/daw2a/bshipalong/config/CorsHttpTest.java).
