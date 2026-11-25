#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
GAME_ID="${GAME_ID:-}"
SHIP_ID="${SHIP_ID:-}"
OFFLINE=false

usage() {
  printf '%s\n' "Uso: $0 [--offline] <acción>" "Acciones: create list list-pending get place-ship replace-ship patch-ship attack-miss attack-hit attack-sink cancel" "Variables: BASE_URL (por defecto http://localhost:8080), GAME_ID y SHIP_ID (obligatorias para acciones con ID)"
}
need_id() {
  if [[ -z "$GAME_ID" ]]; then printf 'GAME_ID es obligatorio para esta acción\n' >&2; exit 2; fi
}
need_ship() {
  need_id
  if [[ -z "$SHIP_ID" ]]; then printf 'SHIP_ID es obligatorio para esta acción\n' >&2; exit 2; fi
}
if [[ "${1:-}" == "--offline" ]]; then OFFLINE=true; shift; fi
ACTION="${1:-}"
if [[ -z "$ACTION" || "$ACTION" == "help" || "$ACTION" == "--help" || "$ACTION" == "-h" ]]; then usage; exit 0; fi
HTTP=(http --check-status --ignore-stdin)
if $OFFLINE; then HTTP+=(--offline); fi

case "$ACTION" in
  create) "${HTTP[@]}" POST "${BASE_URL}/api/games" boardSize:=10 ;;
  list) "${HTTP[@]}" GET "${BASE_URL}/api/games" ;;
  list-pending) "${HTTP[@]}" GET "${BASE_URL}/api/games?status=PENDING" ;;
  get) need_id; "${HTTP[@]}" GET "${BASE_URL}/api/games/${GAME_ID}" ;;
  place-ship) need_id; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/ships" shipName=Patrol length:=2 startX:=1 startY:=1 isHorizontal:=true ;;
  replace-ship) need_ship; "${HTTP[@]}" PUT "${BASE_URL}/api/games/${GAME_ID}/ships/${SHIP_ID}" shipName=PatrolRenamed length:=2 startX:=1 startY:=1 isHorizontal:=true ;;
  patch-ship) need_ship; "${HTTP[@]}" PATCH "${BASE_URL}/api/games/${GAME_ID}/ships/${SHIP_ID}" shipName=Scout ;;
  attack-miss) need_id; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/attacks" x:=0 y:=0 ;;
  attack-hit) need_id; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/attacks" x:=1 y:=1 ;;
  attack-sink) need_id; "${HTTP[@]}" POST "${BASE_URL}/api/games/${GAME_ID}/attacks" x:=2 y:=1 ;;
  cancel) need_id; "${HTTP[@]}" DELETE "${BASE_URL}/api/games/${GAME_ID}" ;;
  *) usage >&2; exit 2 ;;
esac
