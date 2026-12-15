#!/bin/bash
# ============================================================
# make_cloud_init.sh  (op de LABVM, eenmalig)
# Maakt network/cml/ubuntu-te_user-data.yaml: de cloud-init van
# ubuntu-te met de SSH-sleutel van deze LABVM en de repo-URL ingevuld.
# Plak dat bestand in CML: ubuntu-te > Config > user-data (node gewiped).
# ============================================================
set -e
source "$(dirname "$0")/_common.sh"
[ -f ~/.ssh/id_ed25519.pub ] || ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
KEY="$(cat ~/.ssh/id_ed25519.pub)"
IN="$REPO_ROOT/network/cml/ubuntu-te_user-data.template.yaml"
OUT="$REPO_ROOT/network/cml/ubuntu-te_user-data.yaml"
sed -e "s#__LABVM_PUBLIC_KEY__#$KEY#" -e "s#__REPO_URL__#$REPO_URL#" "$IN" > "$OUT"
log "Gemaakt: $OUT"
echo "------------------------------------------------------------"
cat "$OUT"
echo "------------------------------------------------------------"
log "Plak dit in CML: ubuntu-te > Config > user-data"
log "en network/cml/ubuntu-te_network-config.yaml in > network-config"
