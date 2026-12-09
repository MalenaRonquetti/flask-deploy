#!/bin/bash
# ============================================================
# deploy_docker_remote.sh  (NAMIDDAG, uitvoeren op de LABVM)
# Eén commando: prep (Docker), laatste versie uit GitHub,
# images bouwen, oude containers vervangen, nieuwe starten.
# Gebruik: bash scripts/deploy_docker_remote.sh
# ============================================================
set -e
source "$(dirname "$0")/_labvm.sh"
log "=== Deployment (Docker) naar $SSH_USER@$SSH_HOST:$SSH_PORT ==="
check_ssh
remote_update
log "Prep-script (Docker) uitvoeren op de server"
$SSH "bash $APP_DIR/scripts/prep_docker.sh"
log "Images bouwen en containers vervangen"
$SSH "bash $APP_DIR/scripts/deploy_docker.sh"
log "=== Klaar. Test: bash scripts/test_e2e.sh ==="
