# Gemeenschappelijk deel: laadt deploy.conf uit de root van de repo
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$REPO_ROOT/deploy.conf"
APPS="flask_app flask_app_login"
log() { echo "[$(date '+%H:%M:%S')] $*"; }
app_port() { [ "$1" = "flask_app" ] && echo "$PORT_APP" || echo "$PORT_LOGIN"; }
app_url()  { [ "$1" = "flask_app" ] && echo "http://$2:$PORT_APP" || echo "https://$2:$PORT_LOGIN"; }
# Wacht tot /health antwoordt (max. 30 s)
wait_health() {
    local url="$1/health"
    for i in $(seq 1 30); do
        curl -sk --max-time 2 "$url" >/dev/null && { log "OK  $url"; return 0; }
        sleep 1
    done
    log "FOUT: $url antwoordt niet"; return 1
}
# apt-get update die niet stopt op de kapotte Docker-bron van cloud-init
apt_update() {
    if ! sudo apt-get update -q; then
        log "apt update faalde: kapotte Docker-bron verwijderen en opnieuw proberen"
        sudo rm -f /etc/apt/sources.list.d/docker.list
        sudo apt-get update -q
    fi
}
