# Clientes de bshipAlong: HTTPie e Insomnia

Ejemplos manuales para el contrato de trabajo `aula/seguridad-07` de
[bshipAlong](https://github.com/IES-Rafael-Alberti/bshipAlong), con dos tableros, JWT y avatar. No
describen el proyecto `battleship` ni garantizan que esta versión esté publicada.
Arranca bshipAlong por separado siguiendo su README. Su H2 predeterminado pierde
los datos al detenerse. No hace falta usar ambos clientes.

## Preparación y credenciales

Registra dos nombres distintos y contraseñas de al menos 12 caracteres, con
mayúscula, minúscula, dígito y símbolo, y como máximo 72 bytes UTF-8. El alta
es JSON y crea cuentas PLAYER. Inicia sesión con cada una y conserva sus
`accessToken` solo durante la práctica. No los incluyas en archivos, exportaciones,
capturas ni commits; no uses credenciales reales. Las variables de entorno de
Insomnia pueden persistirse localmente: bórralas al terminar y no exportes el
entorno con secretos. HTTPie no usa sesiones guardadas; variables y argumentos
pueden ser visibles a otros procesos del equipo.

### HTTPie

En esta carpeta, con Bash y HTTPie CLI:

```bash
bash httpie.sh                         # ayuda
bash httpie.sh --offline create        # solo muestra la petición
read -r -p 'Usuario: ' USERNAME
read -r -s -p 'Contraseña: ' PASSWORD; echo
export USERNAME PASSWORD
bash httpie.sh register
bash httpie.sh login
read -r -s -p 'accessToken de la respuesta: ' TOKEN; echo
export TOKEN
bash httpie.sh me
```

Repite registro y login para la segunda cuenta; cambia `TOKEN` manualmente al
alternar jugadores. `BASE_URL` por defecto es `http://localhost:8080`, sin
`/api`. La vista `--offline` sustituye siempre usuario, contraseña, token y URL
por valores ficticios; no muestra archivos de avatar. Aun así, no compartas
salidas que contengan identificadores sensibles. `--check-status` devuelve
código no cero ante error HTTP: lee la respuesta antes de repetir una operación.

### Insomnia

Importa `insomnia-bshipalong.json` como archivo y configura `base_url` en el
entorno. Introduce usuario y contraseña de prueba en el entorno para registro
y login; pega el `accessToken` en `token`. Cambia estas variables al alternar
cuentas. Copia manualmente `game_id` y `ship_id` de las respuestas; no envíes
peticiones con identificadores de ejemplo. Las peticiones no encadenan respuestas.
Para estos cuerpos JSON con variables interpoladas, usa nombres y contraseñas de
prueba sin comillas dobles ni barras invertidas, para no romper el JSON.
El listado y el detalle anónimos no incluyen Bearer; para ver tu flota usa
**Obtener partida (participante)**.

## Avatar propio

Después del login, `GET /api/users/me/avatar` devuelve PNG, genérico si aún no
se ha subido ninguno. `PUT` requiere `multipart/form-data`, parte de archivo
llamada `avatar`, y devuelve `204`. Ambos requieren Bearer.

```bash
export AVATAR_OUTPUT=/tmp/avatar-propio.png
bash httpie.sh avatar-get
export AVATAR_FILE=/ruta/a/mi-imagen.png
bash httpie.sh avatar-put
bash httpie.sh avatar-get
```

En Insomnia, selecciona un archivo local en el campo **avatar** de la petición
**Subir avatar**, antes de enviarla; guarda la respuesta binaria de **Ver avatar**
si quieres inspeccionarla. Usa un PNG o JPEG real de hasta 1.000.000 bytes y
4.000.000 píxeles; la petición multipart tiene límite de 1100 KB. Se comprueba
el contenido y se reencodea a PNG. Vacío o dañado: 400; límite excedido: 413;
formato no admitido: 415. Un rechazo conserva el avatar anterior.

## Recorrido de dos jugadores

Usa una partida nueva y un barco de longitud 2 por jugador. Ambas flotas pueden
ocupar `(1,1)` y `(2,1)` porque están en tableros diferentes.

1. Con el token del **creador**, `create`; copia el `id` a `GAME_ID`/`game_id`.
   Comprueba `list-pending` y `get` (listado paginado).
2. Con el token del **rival**, `join`. Con cada token ejecuta `place-ship` y
   copia el identificador de su barco desde su respuesta o detalle autenticado.
3. Con el creador, define `SHIP_ID`/`ship_id` de su barco y prueba
   `replace-ship` y `patch-ship`. Con el token rival sobre ese mismo ID se
   espera `403`: solo el dueño puede editar. Hazlo antes de confirmar la flota.
4. Cada jugador ejecuta `ready`; con ambas flotas confirmadas comienza el
   creador. La flota confirmada queda congelada.
5. Creador: `attack-hit` `(1,1)`. Rival: `attack-miss` `(0,0)`. Creador:
   `attack-sink` `(2,1)`, hunde el último barco rival y gana. Cada ataque válido
   pasa el turno salvo el que termina la partida. No repitas coordenadas.
6. Compara `get` sin token y con cada participante: el anónimo no ve flotas
   ni ataques; cada participante ve su propia flota y resultados de ataques.
   Observa `ownBoardId`, `creatorBoardId`, `turnBoardId`, `winnerBoardId` y
   `targetBoardId`. En Insomnia usa las peticiones de detalle correspondientes.

Para HTTPie, por ejemplo, `export GAME_ID=42` y `export SHIP_ID=7` deben
sustituirse por los valores recibidos. Cambia `TOKEN` según el paso. La colección
usa las mismas acciones. No se incluye cancelación: requiere ADMIN configurado
por separado; consulta el README de la aplicación para probarla.

Opcionalmente ejecuta `logout` con cada token al final; invalida ese token.
Después limpia variables (`unset USERNAME PASSWORD TOKEN GAME_ID SHIP_ID`) y
borra los valores sensibles del entorno local de Insomnia.
