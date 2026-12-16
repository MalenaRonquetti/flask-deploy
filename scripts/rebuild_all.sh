#!/bin/bash
# ============================================================
# rebuild_all.sh  (op de LABVM)
# Na een wipe of herstart van het lab: alles weer up and running
# met één commando.
#   bash scripts/rebuild_all.sh          -> apps als Docker-containers (standaard)
#   bash scripts/rebuild_all.sh venv     -> apps in een venv
#   -y                                   -> niet wachten op Enter
# Voorwaarde: het lab is gestart in CML, met de configs uit network/cml/.
# ============================================================
# ============================================================
# VARIABELEN: ROUTER EN SERVER  (pas hier aan voor een andere opstelling)
# Alles na de wipe gaat VIA DE ROUTER: de LABVM spreekt alleen het externe
# adres van router-1 aan, de Static PAT-regels sturen door naar ubuntu-te.
# ============================================================
ROUTER_IP="192.168.132.100"      # router-1 Ethernet0/0 (extern adres, VMware NAT)
ROUTER_GW="192.168.132.2"        # default gateway van router-1 (VMware NAT)
ROUTER_INSIDE_IP="10.123.7.250"  # router-1 Ethernet0/1 = gateway van de server
ROUTER_PORT_SSH="2222"           # Static PAT: ROUTER_IP:2222  -> SERVER_IP:22
ROUTER_PORT_APP="50505"          # Static PAT: ROUTER_IP:50505 -> SERVER_IP:5050 (+1: 50506 -> 5051)
ROUTER_PORT_LOGIN="55555"        # Static PAT: ROUTER_IP:55555 -> SERVER_IP:5555 (+1: 55556 -> 5556)
SERVER_IP="10.123.7.254"         # ubuntu-te, intern achter router-1
SERVER_USER="cisco"              # gebruiker op ubuntu-te
# ============================================================

# Doorgeven aan deploy.conf en aan de scripts die rebuild_all.sh start
export SSH_HOST="$ROUTER_IP" SSH_PORT="$ROUTER_PORT_SSH" SSH_USER="$SERVER_USER" SERVER_IP
export EXT_PORT_APP="$ROUTER_PORT_APP" EXT_PORT_LOGIN="$ROUTER_PORT_LOGIN"

source "$(dirname "$0")/_labvm.sh"
MODE="docker"; ASK=1
for a in "$@"; do
    case "$a" in venv|docker) MODE="$a" ;; -y) ASK=0 ;; esac
done
START=$(date +%s)

log "=== Variabelen ==="
log "router-1 extern $ROUTER_IP (gateway $ROUTER_GW), intern $ROUTER_INSIDE_IP"
log "server $SERVER_USER@$SERVER_IP, via router: SSH $ROUTER_IP:$ROUTER_PORT_SSH"
log "apps via router: http://$ROUTER_IP:$ROUTER_PORT_APP  https://$ROUTER_IP:$ROUTER_PORT_LOGIN  (+1 voor container 2)"

log "=== 1/6 Lokale repo bijwerken (git pull) ==="
git -C "$REPO_ROOT" pull -q || log "git pull lukte niet, ik ga verder met de lokale versie"

log "=== 2/6 Router-1 bereikbaar? ($SSH_HOST) ==="
for i in $(seq 1 60); do
    ping -c 1 -W 2 "$SSH_HOST" >/dev/null 2>&1 && { log "OK  router-1 antwoordt"; break; }
    [ "$i" = 60 ] && { log "FOUT: $SSH_HOST antwoordt niet. Is het lab gestart en staat de CML-VM op VMware NAT?"; exit 1; }
    sleep 5
done

log "=== 3/6 Wachten op SSH van ubuntu-te (Static PAT $SSH_HOST:$SSH_PORT) ==="
# Na een wipe heeft de server een nieuwe host key: de oude vergeten
ssh-keygen -R "[$SSH_HOST]:$SSH_PORT" >/dev/null 2>&1
for i in $(seq 1 120); do
    timeout 3 bash -c "</dev/tcp/$SSH_HOST/$SSH_PORT" 2>/dev/null && { log "OK  poort $SSH_PORT is open"; break; }
    [ "$i" = 120 ] && { log "FOUT: geen SSH na 10 minuten. Controleer ubuntu-te in CML (IP 10.123.7.254?)"; exit 1; }
    sleep 5
done
# cloud-init zet de sleutel net na het starten van SSH: tot 3 minuten opnieuw proberen
for i in $(seq 1 36); do
    $SSH -o BatchMode=yes true 2>/dev/null && break
    [ "$i" = 1 ] && log "Wachten tot cloud-init de SSH-sleutel op de server zet..."
    sleep 5
done
if ! $SSH -o BatchMode=yes true 2>/dev/null; then
    log "Sleutel nog niet op de server: eenmalig wachtwoord 'cisco' ingeven"
    bash "$REPO_ROOT/scripts/setup_ssh_key.sh" || exit 1
fi
log "OK  SSH zonder wachtwoord werkt"

log "=== 4/6 Wachten tot cloud-init op ubuntu-te klaar is ==="
$SSH "timeout 900 cloud-init status --wait; cloud-init status" || true

log "=== Toestand van de server VOOR de deployment ==="
$SSH 'echo "hostname: $(hostname), opgestart: $(uptime -p)"
      echo "ls -l ~ :"; ls -l ~ | sed "s/^/    /"
      echo "inhoud /data:"; ls /data 2>/dev/null | sed "s/^/    /"
      for c in git docker; do command -v $c >/dev/null && echo "$c: aanwezig" || echo "$c: NIET geinstalleerd"; done
      dpkg -s python3-venv >/dev/null 2>&1 && echo "python3-venv: aanwezig" || echo "python3-venv: NIET geinstalleerd"
      command -v docker >/dev/null && sudo docker ps -a --format "container: {{.Names}} ({{.Status}})"
      df -h / /data | sed "s/^/    /"'
if [ "$ASK" = 1 ]; then
    read -r -p "Druk Enter om de deployment te starten (Ctrl+C = stoppen) " _
fi

# Persistente data: laatste backup van de login-database terugzetten (zie backup_db.sh)
if [ -f "$REPO_ROOT/backups/user_latest.db" ]; then
    if $SSH "test -f $DB_DIR/user.db"; then
        log "Database staat al op de server: backup niet teruggezet"
    else
        log "Backup van de login-database terugzetten (backups/user_latest.db)"
        $SSH "mkdir -p $DB_DIR"
        scp -q -P "$SSH_PORT" "$REPO_ROOT/backups/user_latest.db" "$SSH_USER@$SSH_HOST:$DB_DIR/user.db"
    fi
fi

log "=== 5/6 Deployment ($MODE) ==="
if [ "$MODE" = "venv" ]; then
    bash "$REPO_ROOT/scripts/deploy_venv.sh" || exit 1
else
    bash "$REPO_ROOT/scripts/deploy_docker_remote.sh" || exit 1
fi

log "=== 6/6 End-to-end test ==="
bash "$REPO_ROOT/scripts/test_e2e.sh"
log "=== Toestand NA de deployment ==="
$SSH 'ls -l ~; ls -l ~/flask/; sudo docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null'
log "=== Klaar in $(( ($(date +%s) - START) / 60 )) minuten ==="
