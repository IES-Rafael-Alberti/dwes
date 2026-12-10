# Qué haremos hoy: tableros por jugador (sesión del 09/12)

> Sesión de 2 horas del **miércoles 9 de diciembre**. Este documento orienta
> **qué vamos a ver**: el tablero por jugador ya implementado en el proyecto de
> aula. El profesor **muestra el código terminado**; no se escribe en directo
> por falta de tiempo. Después, tramo de práctica.
>
> **Nota de alcance:** esta ficha es una fotografía de V9/V10, no el contrato
> actual de privacidad. La ampliación posterior protege lecturas y ediciones por
> propietario y bloquea `join` en partidas heredadas sin dueño. El corte
> `cf09a6f` ya está publicado en `bshipAlong`; consulta su
> [guía de tableros y privacidad](https://github.com/IES-Rafael-Alberti/bshipAlong/blob/cf09a6f/docs/guia-tableros-y-privacidad.md)
> o sigue la [práctica de autorización](../../../../03-ejercicios/practica-bshipalong-autorizacion.md).

## Dónde partimos

El proyecto público es
[bshipAlong](https://github.com/IES-Rafael-Alberti/bshipAlong), en la rama
principal (`main`), ya con el tramo de tableros: migraciones **V1–V10**.

```bash
git checkout main
git pull
ls src/main/resources/db/migration/   # debe llegar hasta V10
./mvnw test                            # 173 pruebas, 1 saltada (variante PostgreSQL)
```

El código que se explica hoy ya está publicado: se recorre terminado, no se
escribe en directo. Después de la sesión puedes volver a él con `git log` y
`git diff`. Lo último que se cerró antes fue la **seguridad**: login con JWT,
`/auth/me`, logout con revocación, roles leídos de la cuenta, CORS y política de
contraseñas (V1–V8). Hoy **no reabrimos ninguna decisión de seguridad**.

## La pregunta que abre la clase

Si dos jugadores colocan un barco en la casilla (0,0), ¿deberían chocar?

El modelo anterior tiene **una sola flota por partida**: los barcos se
identifican por `game_id` y las unicidades V4 exigen un nombre y unas
coordenadas únicas **por partida**. Eso era correcto con un tablero; para jugar
dos personas no lo es: son **tableros distintos**. Y ojo: con una sola flota,
un rechazo de colocación «filtra» información del rival, y eso no se arregla
ocultando el JSON ni autenticando; hay que cambiar el **modelo**.

## Qué se muestra, en dos pasos

1. **V9 — un tablero por partida (cortes A y B).** Tabla `board` con **un
   tablero heredado por cada partida existente** (también las vacías),
   `board_id` en `ship` y `attack` rellenado y obligatorio, y unicidades **por
   tablero** — `UNIQUE(board_id, ship_name)` y `UNIQUE(board_id, x, y)` —
   sustituyendo a las de V4. Los datos existentes se conservan: migrar no es
   borrar. Entidad `Board`, repositorio y adaptación del servicio. El contrato
   HTTP no cambia: con un tablero por partida, las respuestas siguen igual.
2. **V10 — un tablero por jugador (corte C).** `board.player_id` (FK a
   `app_user`, anulable para las partidas heredadas). El creador autenticado
   recibe el primer tablero; un segundo jugador entra con
   `POST /api/games/{id}/join` y recibe el suyo (**409** si ya había entrado o
   si la partida está llena, terminada o cancelada; **401** sin token). Cada
   jugador coloca en **su** tablero y ataca el **del rival**. La respuesta
   **enmascara** las posiciones de la flota rival (`startX`, `startY`,
   `length`, `isHorizontal` a `null`). Sin usuario autenticado se conserva el
   comportamiento anterior de tablero único.

## Qué NO es esta sesión

- No hay **turnos** ni condición de victoria sobre dos flotas: cada jugador ya
  tiene su tablero, pero la partida completa es el paso siguiente.
- No hay vistas separadas dueño/rival completas (HTML o clientes dedicados);
  la separación está en el modelo y en la respuesta de la API.
- Las **partidas heredadas** siguen sin dueño porque `game` no guarda quién las
  creó; la base de desarrollo se limpiará y recreará otro día.
- El login y los roles que ya existen **no conceden nada nuevo** sobre los
  tableros: el dueño lo decide `board.player_id`.

## Cómo sabremos que funciona

- Flyway aplica **V9 y V10 sobre una base con datos**: mismas filas de partidas,
  barcos e impactos antes y después, ninguna `board_id` nula, sin huérfanos.
- `BoardUniquenessTest`: el mismo nombre de barco y la misma coordenada se
  **aceptan en tableros distintos** y se **rechazan en un mismo tablero**.
- `GamePlayerAssociationTest` (5 pruebas): reparto de tableros y rechazos de
  `join`, el mismo barco en tableros distintos sin colisión, ataque al tablero
  rival y no al propio, flota rival enmascarada y tablero único legado.
- Suite completa: **173 pruebas H2, 0 fallos, 1 saltada** (variante PostgreSQL).
  Compruébalo con `./mvnw test`; si tu recuento difiere, se anota y se contrasta,
  no se «arregla» borrando pruebas.

## Tramo de práctica

El tiempo que quede es vuestro: **Book Catalog** desde el checkpoint de cada
equipo. Quien tenga las seis entregas cerradas pasa a **Gestión de
Eventos** (tarea abierta en Moodle: seguridad JWT sobre el starter; el mínimo
son las siete tareas del README).

## Documentación de apoyo

- Apunte de [integridad, migraciones y pruebas](https://ies-rafael-alberti.github.io/dwes/ud02-api-rest/ud02a-spring-boot/01-documentacion/04-persistencia/bloque-a/02-integridad-migraciones-y-pruebas/) — § 6: evolucionar el esquema conservando datos (el apunte clave de hoy).
- Guías de BattleShip 06 (asociaciones) y 07 (integridad y PUT/PATCH), en la carpeta BattleShip de Moodle.
- Guía 08 (PostgreSQL y consultas), si llega el tramo de la base real.
