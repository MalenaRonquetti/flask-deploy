#!/bin/bash
# ============================================================
# sample_deployment.sh  (opdracht "Preparing Pipelines", slide 20)
# Volledig geautomatiseerde deployment van sample_app met Docker:
#  1. bestanden van GitHub halen        (map sample_deployment)
#  2. correcte Dockerfile maken
#  3. image bouwen                      (sample_deployment_image)
#  4. container starten met --rm        (sample_deployment_container)
#     --rm: de container verdwijnt vanzelf als hij stopt
#  5. app testen en info over image en container loggen (sample_deploy_log)
#  6. met datum, tijd en andere relevante info in de log
# Gebruik:  bash sample_deployment.sh
# Op de DEVASC VM met een oude Docker:
#           BASE_IMAGE=python:3.12-slim-bullseye bash sample_deployment.sh
# ============================================================
set -e

REPO_URL="https://github.com/yroosel/sample_app.git"
WORK_DIR="sample_deployment"
IMAGE="sample_deployment_image"
CONTAINER="sample_deployment_container"
PORT=5050
BASE_IMAGE="${BASE_IMAGE:-python:3.12-slim}"
LOG="$(pwd)/sample_deploy_log"
D="docker"; docker info >/dev/null 2>&1 || D="sudo docker"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG"; }

echo "==================== $(date '+%Y-%m-%d %H:%M:%S') ====================" >> "$LOG"
log "Deployment gestart door $(whoami) op $(hostname) ($(hostname -I | awk '{print $1}'))"
log "Docker: $($D version --format '{{.Server.Version}}' 2>/dev/null)"

# Opruimen van een vorige uitvoering (het script mag meermaals draaien)
if $D container inspect "$CONTAINER" >/dev/null 2>&1; then
    log "Vorige container $CONTAINER stoppen (--rm verwijdert hem dan)"
    $D stop "$CONTAINER" >/dev/null
fi
rm -rf "$WORK_DIR"

# 1. Bestanden ophalen
log "1. Bestanden ophalen van $REPO_URL"
mkdir -p "$WORK_DIR"
cd "$WORK_DIR"
git clone -q "$REPO_URL" .
log "   Commit: $(git log -1 --format='%h %s (%cd)' --date=short)"
log "   Bestanden: $(ls | tr '\n' ' ')"

# 2. Dockerfile
log "2. Dockerfile maken (basisimage $BASE_IMAGE)"
cat > Dockerfile <<DOCKERFILE
FROM $BASE_IMAGE
WORKDIR /app
RUN pip install --no-cache-dir flask
COPY static ./static/
COPY templates ./templates/
COPY sample_app.py .
EXPOSE $PORT
CMD ["python", "sample_app.py"]
DOCKERFILE
cat Dockerfile >> "$LOG"

# 3. Image bouwen
log "3. Image $IMAGE bouwen"
$D build -q -t "$IMAGE" . >> "$LOG"

# 4. Container starten
log "4. Container $CONTAINER starten (--rm, poort $PORT:$PORT)"
$D run -d --rm --name "$CONTAINER" -p "$PORT:$PORT" "$IMAGE" >> "$LOG"

# 5. Testen
log "5. App testen op http://127.0.0.1:$PORT"
OK=0
for i in $(seq 1 15); do
    if curl -s --max-time 2 "http://127.0.0.1:$PORT" | grep -qi "html"; then OK=1; break; fi
    sleep 1
done
if [ $OK = 1 ]; then
    log "   TEST GESLAAGD: de app antwoordt"
    curl -s "http://127.0.0.1:$PORT" | sed 's/<[^>]*>//g' | grep -v '^\s*$' | sed 's/^/   /' | tee -a "$LOG"
else
    log "   TEST MISLUKT: geen antwoord. Containerlogs:"
    $D logs "$CONTAINER" 2>&1 | tee -a "$LOG" || true
fi

# 6. Info over image en container
log "6. Informatie over image en container"
{
    echo "--- docker image ls $IMAGE"
    $D image ls "$IMAGE"
    echo "--- image: id, aangemaakt, grootte, poorten, startcommando"
    $D image inspect "$IMAGE" --format 'ID={{.Id}}  Created={{.Created}}  Size={{.Size}} bytes  Ports={{.Config.ExposedPorts}}  Cmd={{.Config.Cmd}}'
    echo "--- docker ps (container)"
    $D ps --filter "name=$CONTAINER" --format 'table {{.ID}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}\t{{.Names}}'
    echo "--- docker port"
    $D port "$CONTAINER"
    echo "--- container: IP, AutoRemove (--rm), gestart om"
    $D inspect "$CONTAINER" --format 'IP={{.NetworkSettings.IPAddress}}  AutoRemove={{.HostConfig.AutoRemove}}  StartedAt={{.State.StartedAt}}'
    echo "--- docker logs"
    $D logs "$CONTAINER" 2>&1 | tail -5
} >> "$LOG" 2>&1
log "Klaar. Log: $LOG"
log "Stoppen: $D stop $CONTAINER   (de container verdwijnt dan door --rm)"
[ $OK = 1 ]
