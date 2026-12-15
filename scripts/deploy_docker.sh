#!/bin/bash
# ============================================================
# deploy_docker.sh  (op de server): images bouwen, oude
# containers verwijderen, nieuwe starten met port mapping.
# Per app REPLICAS containers uit hetzelfde image (deploy.conf).
# Alle login-containers delen dezelfde database (volume).
# ============================================================
set -e
source "$(dirname "$0")/_common.sh"
DOCKER="docker"; docker info >/dev/null 2>&1 || DOCKER="sudo docker"
N="${REPLICAS:-1}"

log "Venv-versie stoppen (zelfde poorten)"
bash "$REPO_ROOT/scripts/stop_venv.sh"

# Volgorde: eerst bouwen (de oude containers draaien nog), dan pas vervangen -> korte onderbreking
for app in $APPS; do
    log "== $app: image bouwen (1 image voor $N containers)"
    $DOCKER build -q -t "$app:latest" "$APP_DIR/apps/$app"
done

log "Oude containers stoppen en verwijderen"
OLD=$($DOCKER ps -aq --filter "name=flask_app")
if [ -n "$OLD" ]; then
    $DOCKER stop $OLD >/dev/null
    $DOCKER rm $OLD >/dev/null
    log "Verwijderd: $(echo $OLD | wc -w) container(s)"
fi

for app in $APPS; do
    cport=$(app_port $app)                      # poort in de container
    EXTRA=""
    [ "$app" = "flask_app_login" ] && EXTRA="-v $DB_DIR:/data"   # gedeelde database, overleeft nieuwe containers
    for i in $(seq 1 "$N"); do
        name="${app}_$i"
        hport=$((cport + i - 1))                # poort op de server
        log "Container $name starten: serverpoort $hport -> containerpoort $cport"
        $DOCKER run -d --name "$name" --restart unless-stopped -e INSTANCE="$name" \
            -p "$hport:$cport" $EXTRA "$app:latest" >/dev/null
    done
done

$DOCKER image prune -f >/dev/null              # oude, naamloze images opruimen
ERR=0
for i in $(seq 1 "$N"); do
    wait_health "http://127.0.0.1:$((PORT_APP + i - 1))" || ERR=1
    wait_health "https://127.0.0.1:$((PORT_LOGIN + i - 1))" || ERR=1
done
$DOCKER container ls --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
[ $ERR -eq 0 ] && log "Alle $((N * 2)) containers draaien" || { $DOCKER logs --tail 20 flask_app_login_1; exit 1; }
