#!/bin/bash
# ============================================================
# start_venv.sh  (op de server): stopt oude processen en start
# beide apps op de achtergrond met de Python uit hun eigen venv
# ============================================================
source "$(dirname "$0")/_common.sh"
bash "$REPO_ROOT/scripts/stop_venv.sh"
remove_containers                      # containers gebruiken dezelfde poorten

for app in $APPS; do
    cd "$APP_DIR/apps/$app"
    # nohup + setsid: de app blijft draaien als de SSH-sessie sluit
    DB_PATH="$DB_DIR/user.db" nohup setsid "$VENV_DIR/$app/bin/python" "$app.py" \
        > "$LOG_DIR/$app.log" 2>&1 < /dev/null &
    echo $! > "$RUN_DIR/$app.pid"
    log "$app gestart (pid $!, log: $LOG_DIR/$app.log)"
done

ERR=0
for app in $APPS; do wait_health "$(app_url $app 127.0.0.1)" || ERR=1; done
ss -tlnp 2>/dev/null | grep -E ":($PORT_APP|$PORT_LOGIN) " || true
[ $ERR -eq 0 ] && log "Beide apps draaien in hun venv" || { log "Zie de logs in $LOG_DIR"; exit 1; }
