#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
GAME_ID="${GAME_ID:-}"
SHIP_ID="${SHIP_ID:-}"
TOKEN="${TOKEN:-}"
OFFLINE=false

usage() {
  printf '%s\n' "Uso: $0 [--offline] <acción>" \
    "Acciones: register login me avatar-get avatar-put create list list-pending get join place-ship replace-ship patch-ship ready attack-miss attack-hit attack-sink logout" \
    "Variables: BASE_URL, USERNAME, PASSWORD, TOKEN, GAME_ID, SHIP_ID, AVATAR_FILE, AVATAR_OUTPUT"
}
need() {
  if [[ -z "${!1:-}" ]]; then printf '%s es obligatorio\n' "$1" >&2; exit 2; fi
}
if [[ "${1:-}" == "--offline" ]]; then OFFLINE=true; shift; fi
ACTION="${1:-}"
if [[ -z "$ACTION" || "$ACTION" == "help" || "$ACTION" == "--help" || "$ACTION" == "-h" ]]; then usage; exit 0; fi
if [[ $# -ne 1 ]]; then usage >&2; exit 2; fi

# La vista previa nunca debe mostrar credenciales, tokens ni imágenes reales.
if $OFFLINE; then
  USERNAME=usuario-ficticio PASSWORD='ClaveFicticia1!' TOKEN=token-ficticio
  BASE_URL=http://localhost:8080
fi
HTTP=(http --check-status --ignore-stdin)
if $OFFLINE; then HTTP+=(--offline); fi
auth() { need TOKEN; AUTH=("Authorization:Bearer $TOKEN"); }
game() { need GAME_ID; }
ship() { game; need SHIP_ID; }

case "$ACTION" in
  register|login) need USERNAME; need PASSWORD; "${HTTP[@]}" POST "${BASE_URL}/auth/${ACTION}" "username=$USERNAME" "password=$PASSWORD" ;;
  me) auth; "${HTTP[@]}" GET "${BASE_URL}/auth/me" "${AUTH[@]}" ;;
  avatar-get) auth; if $OFFLINE; then "${HTTP[@]}" GET "${BASE_URL}/api/users/me/avatar" "${AUTH[@]}"; else need AVATAR_OUTPUT; "${HTTP[@]}" --download --output "$AVATAR_OUTPUT" GET "${BASE_URL}/api/users/me/avatar" "${AUTH[@]}"; fi ;;
  avatar-put) auth; if $OFFLINE; then printf '%s\n' 'La vista previa de avatar requiere un archivo ficticio: usa HTTPie --offline -f con avatar@ruta-ficticia.' >&2; exit 2; fi; need AVATAR_FILE; "${HTTP[@]}" --form PUT "${BASE_URL}/api/users/me/avatar" "${AUTH[@]}" "avatar@${AVATAR_FILE}" ;;
  create) auth; "${HTTP[@]}" POST "${BASE_URL}/api/games" "${AUTH[@]}" boardSize:=10 ;;
  list) "${HTTP[@]}" GET "${BASE_URL}/api/games" ;;
  list-pending) "${HTTP[@]}" GET "${BASE_URL}/api/games?status=PENDING" ;;
  get) game; if [[ -n "$TOKEN" ]]; then auth; "${HTTP[@]}" GET "${BASE_URL}/api/games/${GAME_ID}" "${AUTH[@]}"; else "${HTTP[@]}" GET "${BASE_URL}/api/games/${GAME_ID}"; fi ;;
  join|ready) game; auth; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/${ACTION}" "${AUTH[@]}" ;;
  place-ship) game; auth; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/ships" "${AUTH[@]}" shipName=Patrol length:=2 startX:=1 startY:=1 isHorizontal:=true ;;
  replace-ship) ship; auth; "${HTTP[@]}" PUT "${BASE_URL}/api/games/${GAME_ID}/ships/${SHIP_ID}" "${AUTH[@]}" shipName=PatrolRenamed length:=2 startX:=1 startY:=1 isHorizontal:=true ;;
  patch-ship) ship; auth; "${HTTP[@]}" PATCH "${BASE_URL}/api/games/${GAME_ID}/ships/${SHIP_ID}" "${AUTH[@]}" shipName=Scout ;;
  attack-miss) game; auth; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/attacks" "${AUTH[@]}" x:=0 y:=0 ;;
  attack-hit) game; auth; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/attacks" "${AUTH[@]}" x:=1 y:=1 ;;
  attack-sink) game; auth; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/attacks" "${AUTH[@]}" x:=2 y:=1 ;;
  logout) auth; "${HTTP[@]}" POST "${BASE_URL}/auth/logout" "${AUTH[@]}" ;;
  *) usage >&2; exit 2 ;;
esac
