# Gemeenschappelijk deel: laadt deploy.conf uit de root van de repo
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$REPO_ROOT/deploy.conf"
APPS="flask_app flask_app_login"
log() { echo "[$(date '+%H:%M:%S')] $*"; }
app_port() { [ "$1" = "flask_app" ] && echo "$PORT_APP" || echo "$PORT_LOGIN"; }
app_url()  { [ "$1" = "flask_app" ] && echo "http://$2:$PORT_APP" || echo "https://$2:$PORT_LOGIN"; }
# Wacht tot /health antwoordt (max. 30 s)
wait_health() {
    local url="$1/health" i   # i lokaal: anders overschrijft het de lus van de aanroeper
    for i in $(seq 1 30); do
        curl -sk --max-time 2 "$url" >/dev/null && { log "OK  $url"; return 0; }
        sleep 1
    done
    log "FOUT: $url antwoordt niet"; return 1
}

# apt-get update die niet stopt op de kapotte Docker-bron van cloud-init
# (bij de eerste boot had de server geen internet: de GPG-sleutel van download.docker.com ontbreekt)
apt_update() {
    if ! sudo apt-get update -q; then
        log "apt update faalde: kapotte Docker-bron verwijderen en opnieuw proberen"
        sudo rm -f /etc/apt/sources.list.d/docker.list
        sudo apt-get update -q
    fi
}

# Link in de home-map, zodat de deployment zichtbaar is met ls -l ~
home_link() {
    ln -sfn "$BASE_DIR" "$HOME/flask"
    log "Link gemaakt: ~/flask -> $BASE_DIR"
}

# Alle Flask-containers verwijderen (bij overschakelen naar venv)
remove_containers() {
    command -v docker >/dev/null 2>&1 || return 0
    local ids; ids=$(sudo docker ps -aq --filter "name=flask_app" 2>/dev/null)
    [ -n "$ids" ] && sudo docker rm -f $ids >/dev/null && log "Flask-containers verwijderd"
    return 0
}
