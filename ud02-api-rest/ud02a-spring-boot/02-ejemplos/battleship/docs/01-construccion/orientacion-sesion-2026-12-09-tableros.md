# Qué haremos hoy: tableros por jugador (sesión del 09/12)

> Sesión de 2 horas del **miércoles 9 de diciembre**. Este documento es una
> orientación: qué vamos a construir, qué necesitas traer y cómo sabremos que
> funciona. El recorrido paso a paso lo haremos juntos en clase.

## Dónde partimos

El proyecto de aula es
[bshipAlong](https://github.com/IES-Rafael-Alberti/bshipAlong), en la rama
principal (`main`). Antes de empezar:

```bash
git checkout main
git pull
ls src/main/resources/db/migration/   # debe llegar hasta V8
./mvnw test                            # suite en verde antes de tocar nada
```

Lo último que cerramos fue la **seguridad**: login con JWT, `/auth/me`,
logout con revocación, roles leídos de la cuenta, CORS y política de
contraseñas, con las migraciones **V1–V8** aplicadas. Hoy **no reabrimos
ninguna decisión de seguridad**.

## La pregunta que abre la clase

Si dos jugadores colocan un barco en la casilla (0,0), ¿deberían chocar?

Hoy el modelo tiene **una sola flota por partida**: los barcos se identifican
por `game_id` y las unicidades V4 exigen un nombre y unas coordenadas únicas
**por partida**. Eso era correcto con un tablero; para jugar dos personas no
lo es: son **tableros distintos**. Y ojo: con una sola flota, un rechazo de
colocación «filtra» información del rival, y eso no se arregla ocultando el
JSON ni autenticando; hay que cambiar el **modelo**.

## Qué vamos a construir

La evolución `Game → Board → Ship/Attack`, en dos tramos:

1. **Migración V9 (Flyway)**: tabla `board` con **un tablero heredado por cada
   partida existente** (también las vacías), `board_id` en `ship` y `attack`
   rellenado y obligatorio, y unicidades **por tablero** —
   `UNIQUE(board_id, ship_name)` y `UNIQUE(board_id, x, y)` — sustituyendo a
   las de V4. Los datos existentes se conservan: migrar no es borrar.
2. **Código y regresiones**: entidad `Board` y su repositorio; el servicio
   localiza el tablero de la partida (`boardOf`) para colocar y atacar;
   pruebas nuevas que comprueban el comportamiento por tablero.

El contrato HTTP **no cambia** hoy: con un tablero por partida, las respuestas
siguen siendo las mismas.

## Qué NO es esta sesión

- No hay **jugadores** asignados a partidas, ni turnos, ni victoria sobre la
  flota rival: eso es el siguiente corte y no llega a 2 horas.
- No hay vistas separadas dueño/rival (privacidad de flotas): un ataque se
  sigue resolviendo contra la flota de la partida.
- El login y los roles que ya existen **no conceden nada nuevo** sobre los
  tableros.

## Cómo sabremos que funciona

- Flyway aplica V9 **sobre una base con datos**: mismas filas de partidas,
  barcos e impactos antes y después, ninguna `board_id` nula, sin huérfanos.
- `BoardUniquenessTest`: el mismo nombre de barco y la misma coordenada se
  **aceptan en tableros distintos** y se **rechazan en un mismo tablero**.
- Suite completa en verde (en la copia de referencia: 168 pruebas H2); si
  vuestro recuento difiere, se anota y se contrasta, no se «arregla» borrando
  pruebas.

## Tramo de práctica

Los últimos 30 minutos son vuestros: **Book Catalog** desde el checkpoint de
cada equipo. Quien tenga las seis entregas cerradas pasa a **Gestión de
Eventos** (tarea abierta en Moodle: seguridad JWT sobre el starter; el mínimo
son las siete tareas del README).

## Documentación de apoyo

- Apunte de [integridad, migraciones y pruebas](https://ies-rafael-alberti.github.io/dwes/ud02-api-rest/ud02a-spring-boot/01-documentacion/04-persistencia/bloque-a/02-integridad-migraciones-y-pruebas/) — § 6: evolucionar el esquema conservando datos (el apunte clave de hoy).
- Guías de BattleShip 06 (asociaciones) y 07 (integridad y PUT/PATCH), en la carpeta BattleShip de Moodle.
- Guía 08 (PostgreSQL y consultas), si llega el tramo de la base real.
