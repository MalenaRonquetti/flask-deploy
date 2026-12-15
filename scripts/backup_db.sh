#!/bin/bash
# ============================================================
# backup_db.sh  (op de LABVM)
# Kopieert de database van de login-app van de server naar de LABVM
# (backups/user_<datum_tijd>.db en backups/user_latest.db).
# rebuild_all.sh zet user_latest.db terug na een wipe.
# backups/ staat niet op GitHub (*.db staat in .gitignore): de database
# bevat gebruikersnamen en hashes.
# ============================================================
set -e
source "$(dirname "$0")/_labvm.sh"
mkdir -p "$REPO_ROOT/backups"
NAME="user_$(date +%Y%m%d_%H%M%S).db"
check_ssh
$SSH "test -f $DB_DIR/user.db" || { log "Geen database op de server ($DB_DIR/user.db)"; exit 1; }
# sqlite3 .backup maakt een consistente kopie, ook als de app draait
$SSH "command -v sqlite3 >/dev/null && sqlite3 $DB_DIR/user.db \".backup /tmp/user_backup.db\" || cp $DB_DIR/user.db /tmp/user_backup.db"
scp -q -P "$SSH_PORT" "$SSH_USER@$SSH_HOST:/tmp/user_backup.db" "$REPO_ROOT/backups/$NAME"
cp "$REPO_ROOT/backups/$NAME" "$REPO_ROOT/backups/user_latest.db"
log "Backup: backups/$NAME ($(stat -c %s "$REPO_ROOT/backups/$NAME") bytes)"
if command -v sqlite3 >/dev/null; then
    log "Gebruikers in de backup: $(sqlite3 "$REPO_ROOT/backups/$NAME" 'select group_concat(USERNAME, ", ") from USER_SALTED;')"
fi
