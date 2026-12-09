#!/bin/bash
# ============================================================
# prep_venv.sh  (draait OP DE CML-SERVER)
# Bereidt de server voor: software, folders, één venv per app,
# dependencies uit requirements.txt. Mag je meermaals uitvoeren.
# ============================================================
set -e
source "$(dirname "$0")/_common.sh"

# Bij de eerste boot installeert cloud-init nog pakketten: wacht tot apt vrij is
if command -v cloud-init >/dev/null 2>&1; then
    log "Wachten tot cloud-init klaar is..."
    timeout 600 cloud-init status --wait >/dev/null 2>&1 || true
fi

log "1/4 Software controleren (python3, venv, pip, git, curl)"
NEEDED=""
for pkg in python3 python3-venv python3-pip git curl; do
    dpkg -s "$pkg" >/dev/null 2>&1 || NEEDED="$NEEDED $pkg"
done
if [ -n "$NEEDED" ]; then
    log "Installeren:$NEEDED"
    sudo apt-get update -q
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q $NEEDED
else
    log "Alles al aanwezig"
fi

log "2/4 Folders aanmaken in $BASE_DIR"
sudo mkdir -p "$BASE_DIR"
sudo chown "$(id -un):$(id -gn)" "$BASE_DIR"
mkdir -p "$VENV_DIR" "$LOG_DIR" "$RUN_DIR" "$DB_DIR"

log "3/4 Venv per app + dependencies"
for app in $APPS; do
    [ -x "$VENV_DIR/$app/bin/python" ] || python3 -m venv "$VENV_DIR/$app"
    "$VENV_DIR/$app/bin/pip" install -q --upgrade pip
    "$VENV_DIR/$app/bin/pip" install -q -r "$APP_DIR/apps/$app/requirements.txt"
    log "$app: $("$VENV_DIR/$app/bin/pip" list 2>/dev/null | grep -i '^flask ' | tr -s ' ')"
done

log "4/4 Controle"
ls -ld "$VENV_DIR"/* "$LOG_DIR" "$RUN_DIR" "$DB_DIR"
log "prep_venv klaar"
