# Seguridad de `bshipAlong`: contrato y comprobaciones

> **Material en preparación.** Este documento define el comportamiento que
> queremos construir; todavía no contiene la implementación reproducible ni
> acredita que el proyecto de aula esté protegido. No ejecutéis peticiones
> contra un servidor real siguiendo solo esta guía.

## 1. Antes de escribir código

El proyecto tiene cuentas y roles representados como datos. Guardar un rol no
autentica a nadie ni restringe por sí solo una petición. Vamos a separar:

- **Autenticación:** verificar quién hace la petición.
- **Autorización por rol:** decidir qué operaciones permite ese rol.
- **Autorización sobre un recurso:** comprobar además que la persona puede
  actuar sobre *esa* partida o tablero.

La guía teórica complementaria es
`ud02-api-rest/ud02a-spring-boot/01-documentacion/06-seguridad/01-identidad-autorizacion-jwt-y-cors.md`.

## 2. Alcance del primer corte

Mientras no tengamos multijugador y vistas separadas, este es un ejemplo de
control de acceso por roles, **no una partida privada entre dos personas**:

| Operación | Sin credencial | `PLAYER` | `ADMIN` |
|---|---|---|---|
| Login con credenciales válidas | Permitido | Permitido | Permitido |
| Consultar partidas | Permitido en este ejemplo | Permitido | Permitido |
| Crear partida, colocar barcos o disparar | 401 | Permitido | Según matriz que se configure y pruebe |
| Cancelar partida | 401 | 403 | Permitido |

Las lecturas de este corte no son una vista pública segura de un juego real:
las respuestas actuales pueden contener barcos. No publicar esta API con datos
ocultos reales. Se permite a un `PLAYER` crear una partida; no hace falta crear
un administrador automático para gestionar juegos.

La tabla es un contrato didáctico pendiente de implementación. No hay una
garantía de aislamiento entre usuarios por el mero hecho de tener rol `PLAYER`.
Un cliente no puede elegir su propio rol `ADMIN` durante el alta.

## 3. Si el multijugador llega antes

Parar antes de impartir el ejemplo anterior y adaptar código, respuestas y
pruebas al modelo real, no al supuesto. Durante una partida, cada jugador
gestiona su tablero y no debe ver la flota oculta del rival; `ADMIN` puede
revisar todo. Un `PLAYER` crea la partida y otro se une. Al finalizar, se
propone mostrar ambos tableros **en solo lectura**, sin alterar el historial.

La cancelación por `ADMIN` se mantiene. La cancelación por acuerdo de ambos
jugadores queda como ampliación: requiere modelar y probar el consentimiento de
los dos, no basta con permitir un `DELETE` a cualquier `PLAYER`.

Antes de declarar protegida esa versión, comprobar con dos identidades reales:
propietario, rival, tercero y administrador; partida en marcha y finalizada;
lecturas, escrituras y ausencia de filtraciones en DTO y errores. Añadir
reglas de turnos y de acceso a ataques según el contrato que exista entonces.

## 4. Contraseñas y cuentas existentes

Una contraseña se verifica con una función de hash de contraseñas, como BCrypt:
no se cifra para recuperarla después ni se devuelve al cliente. El esquema
actual no tiene credenciales. Una migración deberá permitir conservar cuentas
antiguas sin asignarles una contraseña conocida; una cuenta sin credencial no
podrá iniciar sesión hasta que exista un procedimiento de activación apropiado.

La creación de identidades para la demostración debe hacerse de forma aislada
y controlada. No subir claves, contraseñas, tokens ni `.env` al repositorio.

## 5. Recorrido que tendremos que comprobar

1. Login correcto: respuesta sin hash ni contraseña; token de vida limitada.
2. Login incorrecto: rechazo genérico sin indicar si existe la cuenta.
3. Sin token o con token alterado, caducado o de otro emisor: **401**.
4. Con token válido pero rol insuficiente: **403**.
5. Con identidad autorizada: la petición llega a la lógica y conserva sus
   respuestas de negocio; una solicitud inválida no tiene por qué responder 200.
6. Una prueba con usuario simulado sirve para una parte de la autorización,
   pero **no demuestra** emisión y validación real de JWT.

Un JWT firmado no es secreto: no introducir datos sensibles en sus claims.
Hay que fijar algoritmo y clave esperados, emisor, audiencia si se utiliza,
expiración y política de actualización/revocación de roles. Las claves se
aportan externamente; las de test son independientes y no sirven para producción.

## 6. CORS y CSRF

Un origen combina esquema, host y puerto. CORS regula lo que un navegador
puede leer desde otro origen: no autentica ni sustituye la autorización.
Comprobaremos una petición previa `OPTIONS` con un origen permitido y otro
rechazado. HTTPie permite inspeccionar las cabeceras, pero no reproduce todas
las decisiones del navegador.

Una API que solo acepta bearer en cabecera y no autentica mediante cookies
automáticas tiene un modelo CSRF diferente del MVC con sesión y formularios.
No convertir la configuración de una API bearer en una receta para Thymeleaf.

## 7. Comprobaciones antes de impartir

- Reconstruir migración, login, filtros y pruebas en una copia del corte real.
- Comprobar tests con bearer real, la cadena de filtros activa y la suite previa;
  no resolver regresiones desactivando globalmente la seguridad.
- Verificar H2 y, por separado, cualquier afirmación sobre PostgreSQL.
- Actualizar esta guía con **código completo y comandos reproducidos** antes
  de usarla como instrucciones de construcción. Hasta entonces es un contrato,
  no una receta ni evidencia de funcionamiento.
