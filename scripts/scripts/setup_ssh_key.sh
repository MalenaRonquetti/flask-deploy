#!/bin/bash
# setup_ssh_key.sh  (eenmalig op de LABVM)
# Maakt een SSH-sleutel en zet hem op de server: daarna vraagt SSH geen wachtwoord meer,
# zodat de deployment volledig automatisch loopt. Wachtwoord server: cisco
source "$(dirname "$0")/_common.sh"
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
ssh-copy-id -p "$SSH_PORT" -o StrictHostKeyChecking=accept-new "$SSH_USER@$SSH_HOST"
ssh -p "$SSH_PORT" "$SSH_USER@$SSH_HOST" 'echo "SSH zonder wachtwoord werkt op $(hostname)"'
