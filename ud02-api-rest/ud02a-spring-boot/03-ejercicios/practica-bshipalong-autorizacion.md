# Práctica: ¿quién puede modificar una flota?

Vais a ejecutar una API de Battleship, recorrer una partida entre dos jugadores y comprobar, con evidencias, cómo se autoriza la modificación de un barco. El objetivo no es encontrar formas de saltarse la seguridad, sino explicar y verificar las reglas existentes.

## Alcance y preparación

Trabaja **solo en tu instancia local**, con dos cuentas de prueba propias. No pruebes servicios ajenos ni compartas contraseñas, claves o tokens en la entrega. No modifiques la seguridad de la aplicación.

Necesitas Git, JDK 25 y `openssl`. Clona el repositorio y sitúate en el corte indicado:

```sh
git clone https://github.com/IES-Rafael-Alberti/bshipAlong.git
cd bshipAlong
git checkout cf09a6f
git rev-parse HEAD
```

Comprueba que el resultado comienza por `cf09a6f`. Lee `README.md` y `docs/guia-tableros-y-privacidad.md`: contienen el arranque, las operaciones y las condiciones del juego. Sigue el README para generar la clave de la sesión y arrancar con H2 en memoria. Al detener la aplicación se pierden los datos.

## 1. Preparar una partida

1. Registra dos cuentas y autentícate con cada una. Usa credenciales de prueba distintas y no las incluyas en el informe.
2. Con la primera cuenta crea una partida; con la segunda, únete. Coloca al menos un barco válido en cada tablero. Anota los identificadores necesarios consultando las respuestas de cada propietario.
3. **Antes de confirmar las flotas**, guarda una evidencia del estado del barco del primer jugador vista por su dueño. La guía y `ShipUpdateHttpTest` muestran los formatos de las operaciones.

## 2. Contrastar la propiedad

Reproduce en tu instancia los siguientes controles, basados en `ShipUpdateHttpTest`. Utiliza cuerpos válidos y un barco real de la partida; mantén la flota sin confirmar para no confundir propiedad con reglas de estado.

| Control | Acción | Evidencia que debes recoger |
|---|---|---|
| Positivo | El dueño modifica su barco mediante `PUT` y después `PATCH`. | Estado HTTP y lectura del barco antes y después de cada cambio. |
| Negativo | El rival intenta modificar ese mismo barco mediante `PUT` y `PATCH`. | Estado HTTP de cada petición y lectura posterior con la cuenta propietaria: ¿cambió algún campo? |

Compara nombre, longitud, posición y orientación antes y después de los intentos del rival. La respuesta del rival puede ocultar la flota: **un campo no visible no demuestra que no haya cambiado**. No incluyas las cabeceras de autenticación ni valores secretos en las capturas.

## 3. Completar el recorrido de juego

Confirma ambas flotas, comprueba quién comienza y realiza ataques válidos alternando jugadores hasta obtener una victoria. Registra los cambios de turno y el ganador. Compara el detalle de la partida sin autenticar y con cada jugador, también al finalizar. Explica qué información ve cada uno.

Atacar al tablero rival cuando corresponde el turno es una operación prevista por el juego; no equivale a editar los barcos del rival. Una vez confirmada una flota, ni siquiera su propietario puede modificarla: separa esta regla de la comprobación de propiedad.

## 4. Rastrear y explicar

Contesta citando archivos, métodos y fragmentos concretos del corte:

1. ¿Dónde se determina si una ruta exige autenticación y dónde se exige un rol? ¿Por qué tener una cuenta autenticada no demuestra ser dueño de un barco?
2. Sigue `PUT` y `PATCH` desde el controlador hasta el servicio. ¿Cómo se relacionan barco, tablero y jugador? ¿Qué comprobación impide editar el barco ajeno y qué ocurre si no hay propietario?
3. ¿Qué comprobaciones, distintas de la propiedad, impiden editar una flota? ¿Por qué debe hacerse el contraste del apartado 2 antes de confirmarla?
4. ¿Cómo se decide qué flota aparece en las lecturas? ¿Es suficiente una respuesta vacía para demostrar que no hubo una modificación? Explica también la excepción de los tableros heredados sin dueño, sin confundirla con vuestra partida nueva.
5. Distingue un rechazo por falta de autenticación, uno por autorización y uno por una regla de estado. Apoya cada conclusión en el código o en una prueba; no deduzcas la causa solo por el número HTTP.

## Entrega y criterios

Entrega un informe en PDF o Markdown con el hash comprobado, pasos realizados, tabla de controles, estados HTTP observados, evidencias comparables del antes y después, secuencia de turnos y victoria, respuestas al análisis y referencias a los archivos y métodos. Si algo falla o no se puede reproducir, indica el paso, resultado y limitación sin inventar resultados.

Se valorarán: ejecución y trazabilidad del recorrido; controles válidos y comprobación del estado; diferenciación entre autenticación, rol, propiedad y reglas del juego; explicación apoyada en código y pruebas; claridad y ausencia de secretos.
