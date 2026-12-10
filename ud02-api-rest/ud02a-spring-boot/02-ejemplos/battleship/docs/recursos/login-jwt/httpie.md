# Probar seguridad con Insomnia o HTTPie

> **Material de cortes anteriores.** Para la versión publicada y la práctica
> actual, consulta los [clientes de bshipAlong](../../../../bshipalong-client/README.md).

Este recorrido corresponde a `aula/seguridad-07`: el registro público devuelve `201` y el servidor asigna el rol `PLAYER`. El login devuelve `accessToken`; no hay refresh. El logout autenticado revoca ese mismo token. Mantén la aplicación en local y configura `APP_SECURITY_JWT_SECRET` sin usar la clave pública de los tests. En PostgreSQL, utiliza una base de desarrollo: las cuentas y partidas persisten.

Para probar `ADMIN`, arranca el perfil local `demo` configurando explícitamente `APP_DEMO_ADMIN_USERNAME` y `APP_DEMO_ADMIN_PASSWORD` con credenciales elegidas para tu entorno. Usa un nombre nuevo: si ya existe, el arranque no cambia su contraseña ni le concede `ADMIN`. No compartas la contraseña ni los tokens.

En IntelliJ, abre **Run → Edit Configurations → Environment variables**
en la configuración de `BattleShipAlongApplication`. Añade
`APP_SECURITY_JWT_SECRET` con una clave local en Base64 (al menos 32 bytes
al decodificarla). Puedes generar una con `openssl rand -base64 32`.
No compartas la configuración si contiene secretos. Un `.env` local no
se lee automáticamente: si prefieres usarlo, indica su ruta ahí y confirma
que no está bajo seguimiento de Git. Para el administrador local, añade las
dos variables `APP_DEMO_ADMIN_*` y activa el perfil `demo`.

## Insomnia

Importa [insomnia-bshipalong.json](insomnia-bshipalong.json). Ajusta `base_url` y rellena localmente las credenciales `player_username`, `player_password`, `admin_username` y `admin_password`. No exportes el entorno con credenciales o tokens.

1. Registra una cuenta nueva y haz login como PLAYER. Copia manualmente `accessToken` en `player_token`; consulta `/auth/me` y crea una partida.
2. Ejecuta logout con ese mismo token y comprueba que `/auth/me` responde `401`. Haz login de nuevo y sustituye **solo entonces** `player_token` por el nuevo valor.
3. Haz login como ADMIN y copia su `accessToken` en `admin_token`, sin sobrescribir el token PLAYER. Pon en `game_id` el identificador de una partida **local y desechable** creada o consultada previamente.
4. Comprueba DELETE sin token (`401`), como PLAYER (`403`) y, al final, como ADMIN (`204`). La cancelación es lógica y el GET posterior devuelve `404`. El resto de escrituras de partidas también requieren autenticación.

## HTTPie

Con HTTPie y Python 3, cambia el puerto si es necesario. Usa un nombre nuevo si ya lo registraste. La función solicita la contraseña sin mostrarla; vuelve a introducirla cuando se solicite. No imprimas las variables de token.

```bash
base=http://127.0.0.1:8080
export BSHIP_TEST_USERNAME=pruebas-local
credentials() {
  python3 -c 'import getpass,json,os; print(json.dumps({"username":os.environ["BSHIP_TEST_USERNAME"],"password":getpass.getpass("Contraseña de pruebas: ")}))'
}
credentials | http --check-status POST "$base/auth/register" Content-Type:application/json # 201
http --headers GET "$base/auth/me" # 401
```

Captura el token PLAYER sin mostrarlo y continúa solo si el login ha tenido éxito:

```bash
player_token="$(credentials | http --check-status --body POST "$base/auth/login" Content-Type:application/json | python3 -c 'import json,sys; print(json.load(sys.stdin)["accessToken"])')"
http GET "$base/auth/me" "Authorization:Bearer $player_token" # 200
http GET "$base/api/games" page==0 size==2 # 200
http --ignore-stdin --headers POST "$base/api/games" boardSize:=10 # 401
http --ignore-stdin POST "$base/api/games" "Authorization:Bearer $player_token" boardSize:=10 # 201
http --ignore-stdin --headers POST "$base/auth/logout" "Authorization:Bearer $player_token" # 204, sin cuerpo
http --headers GET "$base/auth/me" "Authorization:Bearer $player_token" # 401
```

Inicia sesión otra vez como PLAYER: sustituye explícitamente su token revocado. Después, indica el nombre del ADMIN configurado en el perfil `demo`; su contraseña se solicita sin mostrarla. Continúa solo si ambos login han tenido éxito.

```bash
player_token="$(credentials | http --check-status --body POST "$base/auth/login" Content-Type:application/json | python3 -c 'import json,sys; print(json.load(sys.stdin)["accessToken"])')"
export BSHIP_ADMIN_USERNAME="$APP_DEMO_ADMIN_USERNAME"
admin_credentials() {
  python3 -c 'import getpass,json,os; print(json.dumps({"username":os.environ["BSHIP_ADMIN_USERNAME"],"password":getpass.getpass("Contraseña de ADMIN: ")}))'
}
admin_token="$(admin_credentials | http --check-status --body POST "$base/auth/login" Content-Type:application/json | python3 -c 'import json,sys; print(json.load(sys.stdin)["accessToken"])')"
```

Sustituye `GAME_ID` por el identificador de una partida **local y desechable**. La última petición DELETE la cancela lógicamente: no la ejecutes sobre datos que quieras conservar.

```bash
game_id=GAME_ID
http --ignore-stdin --headers DELETE "$base/api/games/$game_id" # 401
http --ignore-stdin --headers DELETE "$base/api/games/$game_id" "Authorization:Bearer $player_token" # 403
http --ignore-stdin --headers DELETE "$base/api/games/$game_id" "Authorization:Bearer $admin_token" # 204
http --headers GET "$base/api/games/$game_id" # 404
unset player_token admin_token BSHIP_TEST_USERNAME BSHIP_ADMIN_USERNAME
```

## Referencia avanzada: refresh y logout de 15b

**No corresponde a `aula/seguridad-07`.** Importa por separado [insomnia-bshipalong-15b.json](insomnia-bshipalong-15b.json), la colección conservada para 15b. Estas peticiones requieren la versión que incorpora
[renovación y logout](../../01-construccion/15b-renovacion-y-logout-bshipalong.md).
En Insomnia, después del login, copia **ambos** tokens al entorno local.
Ejecuta **09**, sustituye ambos valores por el nuevo par y ejecuta **10**.
Repite **06** con el JWT de la sesión cerrada: ahora debe dar `401`. Borra
los tokens del entorno antes de exportar.

Con HTTPie, si conservas el comando `credentials` definido arriba, puedes
hacer la misma prueba sin mostrar los tokens. `pair` contiene la respuesta
JSON completa del login o del refresh; no la imprimas:

```bash
pair="$(credentials | http --check-status --body POST "$base/auth/login" Content-Type:application/json)"
# Continúa solo si el login ha tenido éxito.
refresh_body() {
  printf '%s' "$pair" | python3 -c 'import json,sys; print(json.dumps({"refreshToken":json.load(sys.stdin)["refreshToken"]}))'
}

next_pair="$(refresh_body | http --check-status --body POST "$base/auth/refresh" Content-Type:application/json)"
# Continúa solo si el refresh ha tenido éxito.
pair="$next_pair"
unset next_pair
token="$(printf '%s' "$pair" | python3 -c 'import json,sys; print(json.load(sys.stdin)["accessToken"])')"
http --headers GET "$base/auth/me" "Authorization:Bearer $token"     # 200
refresh_body | http --headers POST "$base/auth/logout" Content-Type:application/json # 204
http --headers GET "$base/auth/me" "Authorization:Bearer $token"     # 401
unset pair token
```

Si ejecutaste `unset BSHIP_TEST_USERNAME` al terminar el ejemplo anterior,
vuelve a exportar el nombre de la cuenta antes del nuevo login. No añadas
`Authorization` a las peticiones de refresh o logout.
