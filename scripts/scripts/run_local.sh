#!/bin/bash
# ============================================================
# run_local.sh  (op de LABVM): beide apps lokaal testen
#   bash scripts/run_local.sh venv     -> in een venv
#   bash scripts/run_local.sh docker   -> als containers
#   bash scripts/run_local.sh stop     -> alles stoppen
# ============================================================
source "$(dirname "$0")/_common.sh"
MODE="${1:-venv}"
L="$REPO_ROOT/.local"; mkdir -p "$L"
stop_all() {
    for app in $APPS; do
        [ -f "$L/$app.pid" ] && kill "$(cat "$L/$app.pid")" 2>/dev/null; rm -f "$L/$app.pid"
        docker rm -f "$app" >/dev/null 2>&1 || sudo docker rm -f "$app" >/dev/null 2>&1 || true
    done; sleep 1
}
stop_all
case "$MODE" in
  venv)
    for app in $APPS; do
        [ -x "$L/venv_$app/bin/python" ] || python3 -m venv "$L/venv_$app"
        "$L/venv_$app/bin/pip" install -q -r "$REPO_ROOT/apps/$app/requirements.txt"
        (cd "$REPO_ROOT/apps/$app" && DB_PATH="$L/user.db" nohup "$L/venv_$app/bin/python" "$app.py" > "$L/$app.log" 2>&1 & echo $! > "$L/$app.pid")
        log "$app gestart in venv $L/venv_$app"
    done ;;
  docker)
    D="docker"; docker info >/dev/null 2>&1 || D="sudo docker"
    for app in $APPS; do
        port=$(app_port $app)
        $D build --build-arg BASE_IMAGE=python:3.12-slim-bullseye -t "$app:latest" "$REPO_ROOT/apps/$app"
        $D run -d --name "$app" -p "$port:$port" "$app:latest"
    done
    $D image ls | grep -E "REPOSITORY|flask_app"
    $D container ls ;;
  stop) log "Alles gestopt"; exit 0 ;;
esac
for app in $APPS; do wait_health "$(app_url $app 127.0.0.1)"; done
echo "Browser: http://127.0.0.1:$PORT_APP  en  https://127.0.0.1:$PORT_LOGIN"
