# Gemeenschappelijk deel voor de scripts die op de LABVM draaien
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
SSH="ssh -p $SSH_PORT -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 $SSH_USER@$SSH_HOST"

# Haalt de laatste versie uit GitHub op de server (clone de eerste keer, daarna update)
remote_update() {
    # Waarschuw als er lokale wijzigingen zijn die nog niet op GitHub staan
    if [ -d "$REPO_ROOT/.git" ]; then
        git -C "$REPO_ROOT" fetch -q origin 2>/dev/null || true
        if [ -n "$(git -C "$REPO_ROOT" status --porcelain -- apps scripts deploy.conf)" ] || \
           [ -n "$(git -C "$REPO_ROOT" log origin/$BRANCH..HEAD --oneline 2>/dev/null)" ]; then
            log "LET OP: lokale wijzigingen staan nog niet op GitHub. Eerst: bash scripts/push.sh \"boodschap\""
        fi
    fi
    log "Versie op GitHub: $(git ls-remote "$REPO_URL" "refs/heads/$BRANCH" 2>/dev/null | cut -c1-7)"
    log "Laatste versie uit GitHub ophalen op de server ($BRANCH)"
    $SSH "set -e
        command -v git >/dev/null || { sudo apt-get update -q && sudo apt-get install -y -q git; }
        sudo mkdir -p $BASE_DIR && sudo chown \$(id -un): $BASE_DIR
        if [ -d $APP_DIR/.git ]; then
            git -C $APP_DIR fetch -q origin
            git -C $APP_DIR reset -q --hard origin/$BRANCH
        else
            git clone -q -b $BRANCH $REPO_URL $APP_DIR
        fi
        echo \"Server staat op commit: \$(git -C $APP_DIR log -1 --format='%h %s (%cr)')\""
}

check_ssh() {
    $SSH true 2>/dev/null || {
        log "FOUT: geen SSH naar $SSH_USER@$SSH_HOST:$SSH_PORT"
        log "Controleer Static PAT op R1 en voer eenmalig scripts/setup_ssh_key.sh uit"
        exit 1; }
}
