# Identidad, autorización, JWT y CORS en una API

Para dudas concretas sobre el código de aula, consulta el
[FAQ de CORS, JWT y roles en bshipAlong](02-faq-cors-jwt-y-roles-bshipalong.md).

Este documento prepara el trabajo de seguridad de `bshipAlong`. Primero aclara
qué problema resuelve cada pieza y qué se debe comprobar. El código y las pruebas
del proyecto deben acompañarlo: leer estas explicaciones no activa la seguridad.

## 1. ¿Quién hace qué?

Hasta ahora hemos representado usuarios, perfiles y roles como datos. Eso no
significa que una petición esté autenticada ni que el servidor compruebe permisos.
Distinguimos:

- **Identificación:** decir «soy `ana`».
- **Autenticación:** comprobar una credencial y establecer una identidad.
- **Autorización:** decidir si esa identidad puede realizar una operación.
- **Propiedad:** comprobar si esa operación afecta a un recurso que corresponde
  a esa identidad. Tener rol `PLAYER` no demuestra ser propietario de cualquier
  partida o tablero.

Una contraseña debe verificarse mediante una función de hash para contraseñas,
como BCrypt, y no guardarse ni devolverse en claro. No es cifrado reversible.
Con `PasswordEncoder` se compara la contraseña recibida con el hash almacenado.
No se anotan credenciales ni tokens en logs, capturas, repositorios o prompts.

## 2. Primera matriz de acceso

Antes de configurar filtros es necesario acordar el contrato. Una propuesta para
una API didáctica es:

| Petición | Sin identidad | `PLAYER` | `ADMIN` |
|---|---|---|---|
| Consultar partidas públicas | Permitido, si se decide que son públicas | Permitido | Permitido |
| Crear o modificar recursos de juego | 401 | Permitido según reglas y propiedad | Según política acordada |
| Cancelación administrativa | 401 | 403 | Permitida |

Esta tabla es una **propuesta**, no describe permisos ya implementados. En
Battleship no se debe llamar «público» a un DTO que incluye posiciones de barcos
ocultos. Mientras no existan jugadores, tableros y vistas separadas, una política
de roles no resuelve el secreto de la flota ni acredita multijugador.

- **401:** falta una credencial válida o no se ha podido autenticar.
- **403:** hay identidad, pero no dispone del permiso necesario.
- **404:** el recurso no existe; algunas políticas usan 404 para no revelar su
  existencia, pero debe ser una decisión deliberada y coherente.

Las respuestas y errores de los filtros de seguridad no siempre pasan por el
`@RestControllerAdvice`: la cadena de filtros puede rechazar la petición antes
de que llegue al controlador.

## 3. Contraseñas y cuentas existentes

El modelo de identidades anterior no incluye contraseñas. Para añadirlas hay
que diseñar una nueva migración y tratar explícitamente cuentas ya guardadas:
no debemos asignar a todas una contraseña conocida ni guardar una contraseña
en claro. Una cuenta sin credencial puede permanecer sin posibilidad de login
hasta completar un proceso seguro de activación.

En un alta pública, el cliente no debe poder autoconcederse `ADMIN`: los roles
se seleccionan en servidor según una política controlada. La clave única de
nombre de usuario en BD sigue siendo necesaria aunque se compruebe antes en el
servicio; la comprobación previa no elimina carreras concurrentes.

Para pruebas se usan identidades y credenciales **ficticias**, creadas de forma
aislada. Un resultado verde no acredita que las contraseñas o claves de un
entorno real estén bien gestionadas.

## 4. ¿Qué es un JWT?

Un **JSON Web Token** suele contener una cabecera, un conjunto de datos llamados
*claims* y una firma. No es una contraseña y su contenido no es secreto por
estar codificado: no incluir contraseñas ni información que no deba conocer
quien lo recibe.

En un recorrido de ejemplo:

1. El cliente envía credenciales a un endpoint de login sobre una conexión segura.
2. Si son correctas, recibe un token de corta duración.
3. Envía `Authorization: Bearer <token>` en las siguientes peticiones.
4. El servidor comprueba la firma y las condiciones del token antes de aceptarlo.
5. A partir de la identidad y autoridades verificadas, decide si permite la operación.

Entre las comprobaciones están algoritmo y clave esperados, caducidad y, según
el contrato, emisor y destinatario. Un token manipulado, caducado o para otra
aplicación no debe aceptarse. La clave privada o secreta no pertenece al código
fuente ni al JAR; una clave efímera de pruebas no sirve para mantener sesiones
de producción. Guardar claves reales en configuración externa o un gestor de
secretos apropiado.

Que un token esté firmado **no** implica que los permisos sigan siendo actuales
si cambiamos los roles después de emitirlo. Hay que decidir cuándo se consultan
los roles, cuánto vive el token y qué política de revocación se necesita.

## 5. Spring Security y pruebas

`SecurityFilterChain` define cómo se procesan las peticiones antes de llegar al
controlador. Para una API sin sesión basada en bearer, se puede configurar
política sin estado. Esto no convierte automáticamente en segura una aplicación
que también utilice cookies o sesiones de navegador.

Un plan de pruebas debe cubrir al menos:

1. Acceso anónimo a cada operación pública y protegida.
2. Login válido e inválido, sin devolver hashes ni datos sensibles.
3. Token válido, manipulado y caducado; emisor y audiencia si se utilizan.
4. Identidad con rol suficiente y con rol insuficiente; respuestas 401/403.
5. Reglas de propiedad cuando se introduzcan jugadores y tableros.
6. Regresiones de los endpoints existentes, con autenticación apropiada, sin
   desactivar silenciosamente la cadena de seguridad para toda la suite.

Un test con un usuario simulado comprueba una parte de la autorización, pero no
demuestra por sí solo que un JWT real se emita y valide. Para eso hacen falta
pruebas con tokens reales y los filtros activos.

## 6. CORS no es autorización

Un **origen** combina esquema, host y puerto. El navegador puede enviar primero
una petición *preflight* `OPTIONS` para preguntar si puede realizar una llamada
desde otro origen. El servidor debe responder de acuerdo con una política que
limite orígenes, métodos y cabeceras según el cliente previsto.

CORS es una restricción del navegador, no autentica usuarios ni protege un
endpoint frente a clientes que no son navegadores. Si se admiten credenciales,
no debe combinarse indiscriminadamente con un origen comodín. Una comprobación
con HTTPie puede inspeccionar cabeceras, pero no reproduce por completo la
aplicación de la política por el navegador.

## 7. CSRF, bearer y sesiones

CSRF importa especialmente cuando un navegador adjunta automáticamente
credenciales, por ejemplo cookies de sesión. Una API exclusivamente bearer en
cabecera, sin autenticación automática por cookies, tiene un modelo distinto.
Desactivar CSRF sin documentar el tipo de cliente y credencial no es una receta
general; al pasar a MVC con sesión y formularios habrá que volver a tratarlo.

## 8. Siguiente paso

Construiremos estos elementos gradualmente en `bshipAlong`, adaptando migraciones,
contratos y pruebas a su estado real. Una explicación o un fragmento aislado no
sustituyen una implementación probada de extremo a extremo.

Referencias oficiales: [Spring Security — JWT Resource Server](https://docs.spring.io/spring-security/reference/servlet/oauth2/resource-server/jwt.html)
y [protección CSRF](https://docs.spring.io/spring-security/reference/servlet/exploits/csrf.html).
