#!/bin/bash
# ============================================================
# push.sh  (op de LABVM): wijzigingen met git naar GitHub sturen
# Gebruik: bash scripts/push.sh "korte beschrijving van de wijziging"
# ============================================================
set -e
source "$(dirname "$0")/_common.sh"
MSG="${1:-update $(date '+%d/%m %H:%M')}"
cd "$REPO_ROOT"
git add -A
if git diff --cached --quiet; then
    log "Niets te committen"
else
    git commit -m "$MSG"
fi
git push origin "$BRANCH"
log "Op GitHub: $(git log -1 --format='%h %s')"
