#!/bin/bash
# ============================================================
# deploy_venv.sh  (VOORMIDDAG, uitvoeren op de LABVM)
# Eén commando: laatste versie uit GitHub op de server,
# prep-script uitvoeren, beide apps starten in hun venv.
# Gebruik: bash scripts/deploy_venv.sh
# ============================================================
set -e
source "$(dirname "$0")/_labvm.sh"
log "=== Deployment (venv) naar $SSH_USER@$SSH_HOST:$SSH_PORT ==="
check_ssh
remote_update
log "Prep-script uitvoeren op de server"
$SSH "bash $APP_DIR/scripts/prep_venv.sh"
log "Apps starten op de server"
$SSH "bash $APP_DIR/scripts/start_venv.sh"
log "=== Klaar. Test: bash scripts/test_e2e.sh ==="
