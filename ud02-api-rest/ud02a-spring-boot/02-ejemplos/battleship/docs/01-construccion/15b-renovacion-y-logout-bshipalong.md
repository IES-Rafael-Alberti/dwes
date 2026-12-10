# Renovación y cierre de sesión en `bshipAlong`

> **Corte histórico.** La v1 docente publicada no emite tokens de renovación.
> Para su flujo de autenticación, consulta el
> [README de bshipAlong](https://github.com/IES-Rafael-Alberti/bshipAlong).

Esta guía propone explicar y demostrar **código ya terminado**, no escribirlo
en directo. Tras la [guía 15](15-login-jwt-bshipalong.md), el objetivo es
entender cómo renovar una sesión y cerrarla sin afectar a otra.

## 1. Qué credencial se utiliza

| Operación | Credencial | Resultado esperado |
|---|---|---|
| Login | Nombre y contraseña | Un JWT de acceso y un refresh opaco, con sus plazos |
| `POST /auth/refresh` | `{"refreshToken":"..."}` en el cuerpo | Un nuevo par y sus plazos; el refresh anterior deja de servir para renovar |
| `POST /auth/logout` | `{"refreshToken":"..."}` en el cuerpo | 204; se cierra esa sesión sin revelar si el identificador válido existía |
| Petición protegida | JWT de acceso como bearer | Acceso sujeto a la validación y autorización correspondientes |

En refresh y logout **no se exige bearer**: el refresh es la credencial.
No envíes un bearer caducado o revocado a esos endpoints; el filtro podría
rechazarlo antes de procesar el cuerpo. El cliente debe reemplazar el par tras
renovar. Las respuestas de login y refresh no deben almacenarse en caché HTTP.
Ambas respuestas incluyen `accessToken`, `tokenType`, `accessExpiresAt`,
`refreshToken` y `refreshExpiresAt`.

## 2. Recorrido de la demostración

Usa datos de prueba y dos sesiones independientes A y B del mismo usuario.
Presenta los resultados siguientes como **expectativas a comprobar**, no como
pruebas ya ejecutadas:

1. Inicia sesión dos veces y conserva por separado los pares A y B. Comprueba
   que ambos JWT reciben `200` al consultar `GET /auth/me`.
2. Renueva A enviando su refresh en el cuerpo, sin bearer. Guarda el nuevo
   par A y comprueba que funciona. Intenta reutilizar el refresh anterior:
   debe devolver `401`. Comprueba también que el JWT anterior de A
   recibe `401`: la renovación lo revoca.
3. Cierra A con su refresh actual, sin bearer. Espera 204; después comprueba
   que ni su JWT ni su refresh permiten continuar la sesión.
4. Comprueba que el JWT de B sigue accediendo y que su refresh todavía puede
   renovar. Cierra B al terminar.

Cada sesión tiene como máximo un access vigente. Una petición en vuelo con el
JWT anterior puede recibir 401 al coincidir con una renovación. Un refresh
anterior reconocido permite **cerrar**, pero nunca renovar: así el logout
puede cerrar la sesión aunque otra petición haya rotado el refresh primero.
El vencimiento de la sesión es absoluto, de siete días; renovar no lo amplía
indefinidamente. Los JWT anteriores al nuevo contrato requieren iniciar sesión
de nuevo.

## 3. Qué enseñar en el código terminado

- Localiza la emisión del JWT con `sid` y `jti`, y la generación del refresh
  opaco. La sesión guarda el identificador y expiración del access actual;
  de los refresh se conservan hashes, no valores completos.
- Sigue la renovación: comprueba la credencial y el estado después de tomar
  el bloqueo; consume el refresh, revoca el `jti` anterior y emite el par
  nuevo en una misma transacción. Explica por qué dos usos simultáneos no
  deben ganar ambos.
- Sigue el logout y la validación del JWT: el cierre revoca el access actual
  e impide renovar esa sesión; el decoder valida el JWT antes de consultar la
  revocación. Se conserva el `jti` revocado hasta terminar también la
  tolerancia temporal del validador.
- Muestra `LogoutRefreshHttpIntegrationTest`: cinco pruebas cubren
  dos sesiones, rotación, reutilización rechazada, cierre, concurrencia
  y caducidad, además del rechazo de JWT anteriores sin `sid` ni `jti`.
  Desde `bshipAlong`:

  ```bash
  ./mvnw -Dtest=LogoutRefreshHttpIntegrationTest test
  ```

- Para el recorrido manual, usa las peticiones de
  [ejemplos de HTTPie para 15b](../recursos/login-jwt/httpie.md#referencia-avanzada-refresh-y-logout-de-15b)
  o [colección de Insomnia de 15b](../recursos/login-jwt/insomnia-bshipalong-15b.json).

La suite completa pasó 108 pruebas en H2. En PostgreSQL 18.1 desechable se
aplicaron V1–V7 y se comprobó el flujo HTTP de alta, login, refresh y logout.
No se ejecutó sobre la base de desarrollo en uso. Si una base ya aplicó una
versión previa de V7, revisa su historial de Flyway antes de arrancar: no
edites una migración aplicada ni uses `repair` para encubrir cambios de esquema.

## 4. Comparar alternativas

| Estrategia | Ventaja | Inconveniente |
|---|---|---|
| Lista de `jti` revocados | Invalida de inmediato un access concreto; permite cerrar una sola sesión | Requiere estado, consulta coherente y limpieza segura tras la ventana de aceptación |
| Revocar solo el refresh | Menos estado y comprobaciones para cada access | Un access ya emitido sigue siendo utilizable hasta caducar; el cierre no es inmediato |
| Versión de usuario | Incrementarla invalida de forma sencilla los tokens de ese usuario | Normalmente cierra todas sus sesiones; requiere consultar una versión actualizada |

La solución de la demostración utiliza revocación por `jti` y sesiones con
refresh rotatorio: las alternativas no ofrecen la misma semántica de cierre.

## 5. Precauciones

Un refresh es una credencial: usa valores de prueba, no los publiques ni los
registres en logs, capturas, repositorios o clientes compartidos. Tampoco
expongas contraseñas ni JWT reales. El almacenamiento seguro en un cliente web
real, HTTPS y las defensas frente a XSS y CSRF requieren diseño adicional.

La revocación inmediata cuesta consultas y almacenamiento compartido; hay que
limpiar registros vencidos sin reducir la ventana de tolerancia y mantener la
coherencia entre procesos. La rotación exige bloqueo y transacción; los hashes
de refresh consumidos se conservan hasta el final de la sesión para reconocer
un logout concurrente. Son costes deliberados, no un JWT sin estado.
