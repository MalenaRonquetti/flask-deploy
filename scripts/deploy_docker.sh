#!/bin/bash
# ============================================================
# deploy_docker.sh  (op de server): images bouwen, oude
# containers verwijderen, nieuwe starten met port mapping
# ============================================================
set -e
source "$(dirname "$0")/_common.sh"
DOCKER="docker"; docker info >/dev/null 2>&1 || DOCKER="sudo docker"

log "Venv-versie stoppen (zelfde poorten)"
bash "$REPO_ROOT/scripts/stop_venv.sh"

for app in $APPS; do
    port=$(app_port $app)
    log "== $app: image bouwen"
    $DOCKER build -q -t "$app:latest" "$APP_DIR/apps/$app"
    if $DOCKER container inspect "$app" >/dev/null 2>&1; then
        log "Oude container $app stoppen en verwijderen"
        $DOCKER rm -f "$app" >/dev/null
    fi
    EXTRA=""
    [ "$app" = "flask_app_login" ] && EXTRA="-v $DB_DIR:/data"   # database overleeft een nieuwe container
    log "Container $app starten: serverpoort $port -> containerpoort $port"
    $DOCKER run -d --name "$app" --restart unless-stopped -p "$port:$port" $EXTRA "$app:latest" >/dev/null
done

$DOCKER image prune -f >/dev/null          # oude, naamloze images opruimen
ERR=0
for app in $APPS; do wait_health "$(app_url $app 127.0.0.1)" || ERR=1; done
$DOCKER container ls --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
[ $ERR -eq 0 ] && log "Beide containers draaien" || { $DOCKER logs --tail 20 flask_app_login; exit 1; }
