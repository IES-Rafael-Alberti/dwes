# Peticiones de bshipAlong con HTTPie e Insomnia

Ejemplos para probar manualmente la API que se está construyendo en clase.
Usa [el script de HTTPie](httpie.sh) o importa
[la colección de Insomnia](insomnia-bshipalong.json). Ambos contienen las mismas
operaciones; no hace falta utilizar los dos clientes a la vez.

## 1. Qué versión cubren

> Para `aula/seguridad-07`, usa los [ejemplos de HTTPie con JWT](../battleship/docs/recursos/login-jwt/httpie.md)
> o la [colección de Insomnia de seguridad](../battleship/docs/recursos/login-jwt/insomnia-bshipalong.json).
> El script y la colección de esta carpeta son anteriores a la seguridad.

**Checkpoint: 19 de noviembre de 2026.** La aplicación de aula `bshipAlong`
escucha por defecto en `http://localhost:8080`, no exige autenticación y devuelve
un **array** en `GET /api/games`. El único filtro HTTP actual es `status`.

La ordenación y la paginación se están incorporando progresivamente: tener
métodos de repositorio con `Sort` no añade parámetros al controlador. No se
incluyen todavía peticiones de paginación ni endpoints de autenticación.

El proyecto terminado `battleship` comparte rutas del juego, pero **no el mismo
contrato completo**: tiene seguridad y un listado paginado. Su colección anterior
`battleship/insomnia-battleship.json` se conserva aparte. No utilizar estos
ejemplos como prueba de equivalencia entre ambos proyectos.

## 2. HTTPie: una petición por ejecución

Requisitos: Bash, HTTPie CLI (`http`) y la aplicación arrancada por separado.
Abre una terminal en esta carpeta. Sin argumentos, el script solo muestra ayuda:

```bash
bash httpie.sh
```

Para ver una petición **sin enviarla**:

```bash
bash httpie.sh --offline create
```

Para enviarla a tu instancia local de desarrollo:

```bash
export BASE_URL=http://localhost:8080
bash httpie.sh create
```

`BASE_URL` no lleva `/api`: el script añade la ruta. Copia el `id` de la respuesta
de creación y úsalo para las siguientes peticiones; no supongas que empieza en 1:

```bash
export GAME_ID=42 # Sustituir por el id recibido.
bash httpie.sh get
bash httpie.sh list
bash httpie.sh list-pending
```

Los enteros y booleanos se envían como JSON, no como cadenas ni formulario.
En HTTPie, `boardSize:=10` es un número y `isHorizontal:=true` es un booleano;
`status==PENDING` es un parámetro de consulta. El script usa `--check-status`:
una respuesta HTTP de error termina con código distinto de cero, pero eso no
significa que la petición no se haya enviado. Lee la respuesta antes de repetir.

## 3. Insomnia: importar y configurar

1. En Insomnia, selecciona **Import → File / From File**, según la versión,
   y elige `insomnia-bshipalong.json` (exportación JSON v4).
2. Abre el entorno de la colección. Comprueba `base_url`:
   `http://localhost:8080`, sin `/api`.
3. Ejecuta **Crear partida** y copia el `id` devuelto a `game_id`.
4. Tras colocar un barco, copia su `ships[].id` a `ship_id`.

Los identificadores se introducen manualmente. Las peticiones no capturan
automáticamente la respuesta anterior ni ejecutan una secuencia oculta. No
envíes las que conservan `REPLACE_WITH_GAME_ID` o `REPLACE_WITH_SHIP_ID`.

## 4. Recorrido del juego

Usa una **partida nueva de tamaño 10 y un único barco** para este recorrido.
Conserva el mismo `GAME_ID`/`game_id` hasta terminar. Los nombres de acción
de la tabla corresponden al script; Insomnia agrupa las peticiones equivalentes.

| Paso | Acción HTTPie | Qué comprobar |
|---|---|---|
| 1 | `create` | `201`, partida `PENDING`; copiar su id |
| 2 | `get`, `list-pending` | La partida existe y está pendiente |
| 3 | `place-ship` | `201`, barco de longitud 2 desde `(1,1)`, horizontal; partida `IN_PROGRESS` |
| 4 | `replace-ship` | `200`, reemplazo completo del barco, sin cambiar su ubicación |
| 5 | `patch-ship` | `200`, cambia solo el nombre a `Scout` |
| 6 | `attack-miss` | `201`, ataque `(0,0)` sin impacto |
| 7 | `attack-hit` | `201`, impacto en `(1,1)`; aún queda una casilla del barco |
| 8 | `attack-sink` | `201`, impacto en `(2,1)`; único barco hundido y partida `WON` |

Después de `place-ship`, obtén el identificador del barco del array `ships` de
la respuesta o de `get`:

```bash
export SHIP_ID=7 # Sustituir por ships[].id, no por el id de la partida.
bash httpie.sh replace-ship
bash httpie.sh patch-ship
```

**PUT y PATCH van antes del primer ataque.** Aunque la partida ya esté
`IN_PROGRESS` tras colocar el barco, el servicio permite editarlo mientras no
haya ataques. Después, la edición se rechaza. No repitas automáticamente
colocaciones o ataques: los nombres de barco y las coordenadas atacadas tienen
restricciones de unicidad.

Para probar cancelación, crea **otra partida**, actualiza `GAME_ID`/`game_id` y
ejecuta `cancel`. Se espera `204` sin cuerpo; deja de aparecer entre las activas.
No uses para ello la partida que ya terminó en `WON`: no se puede cancelar.
DELETE es una cancelación lógica, no una limpieza general de la base de datos.

## 5. Operaciones incluidas

| Método y ruta | Datos |
|---|---|
| `POST /api/games` | `boardSize` |
| `GET /api/games` | Sin filtro o `status=PENDING` |
| `GET /api/games/{id}` | Identificador de partida |
| `POST /api/games/{id}/ships` | `shipName`, `length`, `startX`, `startY`, `isHorizontal` |
| `PUT /api/games/{id}/ships/{shipId}` | Los cinco campos del barco |
| `PATCH /api/games/{id}/ships/{shipId}` | Solo `shipName` en este ejemplo |
| `POST /api/games/{id}/attacks` | `x`, `y` |
| `DELETE /api/games/{id}` | Sin cuerpo |

El PATCH de la rama principal usa `JsonNode`: rechaza campos desconocidos,
un objeto vacío y valores `null`. La variante con DTO tiene otro contrato;
el cambio de nombre de este ejemplo funciona con ambos, pero no demuestra que
sean equivalentes.

Para interpretar errores y reglas, consulta las guías de
[integridad y actualización](../battleship/docs/01-construccion/07-integridad-y-actualizacion-bshipalong.md)
y [PostgreSQL y consultas](../battleship/docs/01-construccion/08-postgresql-y-consultas-bshipalong.md).
No se necesita borrar datos, cambiar de perfil ni configurar PostgreSQL para
usar estos clientes: deben apuntar a la aplicación que hayas arrancado.
