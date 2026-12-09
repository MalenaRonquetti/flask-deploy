#!/bin/bash
# stop_venv.sh  (op de server): stopt de apps die in een venv draaien
source "$(dirname "$0")/_common.sh"
for app in $APPS; do
    pidfile="$RUN_DIR/$app.pid"
    if [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; then
        kill "$(cat "$pidfile")" && log "$app gestopt (pid $(cat "$pidfile"))"
    fi
    rm -f "$pidfile"
    pkill -f "$VENV_DIR/$app/bin/python" 2>/dev/null || true   # vangnet
done
sleep 1
