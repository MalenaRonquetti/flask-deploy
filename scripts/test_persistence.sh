#!/bin/bash
# ============================================================
# test_persistence.sh  (op de LABVM): bewijst dat de database van
# de login-app persistent is.
#  1. gebruiker aanmaken op container 1
#  2. alle containers verwijderen en opnieuw aanmaken (deploy_docker.sh)
#  3. inloggen met dezelfde gebruiker op container 2  -> moet lukken
# ============================================================
source "$(dirname "$0")/_labvm.sh"
U="persist$(date +%H%M%S)"; P="Test123!"
L1="https://$SSH_HOST:$EXT_PORT_LOGIN"; L2="https://$SSH_HOST:$((EXT_PORT_LOGIN + 1))"
check_ssh
log "1. Gebruiker $U aanmaken op container 1 ($L1)"
curl -sk -X POST -F "username=$U" -F "password=$P" "$L1/signup" | grep -o "Account[^<]*\|Container: <b>[^<]*"
log "   Containers nu:"; $SSH "sudo docker ps --format '   {{.Names}} gestart {{.RunningFor}}'"
log "2. Alle containers verwijderen en opnieuw starten"
$SSH "bash $APP_DIR/scripts/deploy_docker.sh" | grep -E "Verwijderd|starten|draaien"
log "   Containers nu (nieuw!):"; $SSH "sudo docker ps --format '   {{.Names}} gestart {{.RunningFor}}'"
log "3. Inloggen met $U op container 2 ($L2)"
OUT=$(curl -sk -X POST -F "username=$U" -F "password=$P" "$L2/login")
echo "$OUT" | grep -o "Welkom[^<]*\|Ongeldige[^<]*\|Container: <b>[^<]*"
log "Database op de server: $DB_DIR/user.db (volume -v $DB_DIR:/data)"
$SSH "ls -l $DB_DIR/"
echo "$OUT" | grep -q "Welkom" && log "PASS: de gebruiker overleeft het vervangen van de containers" \
                              || { log "FAIL: gebruiker niet gevonden"; exit 1; }
