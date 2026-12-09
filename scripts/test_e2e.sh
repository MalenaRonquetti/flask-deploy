#!/bin/bash
# ============================================================
# test_e2e.sh  (op de LABVM): end-to-end tests
#  - extern: LABVM -> R1 (Static PAT) -> server -> app
#  - intern: op de server zelf (via SSH) naar 127.0.0.1 en 10.123.7.254
# Resultaat komt ook in docs/testresultaten/<datum_tijd>.txt
# ============================================================
source "$(dirname "$0")/_labvm.sh"
OUT="$REPO_ROOT/docs/testresultaten/test_$(date +%Y%m%d_%H%M%S).txt"
mkdir -p "$(dirname "$OUT")"
PASS=0; FAIL=0
check() {  # check "omschrijving" "verwachte tekst" commando...
    local desc="$1" expect="$2"; shift 2
    local result; result=$("$@" 2>&1)
    if echo "$result" | grep -q "$expect"; then echo "PASS  $desc"; PASS=$((PASS+1))
    else echo "FAIL  $desc  (kreeg: $(echo "$result" | head -c 120))"; FAIL=$((FAIL+1)); fi
}
U="test$(date +%H%M%S)"; P="Test123!"
EXT_APP="http://$SSH_HOST:$EXT_PORT_APP"; EXT_LOGIN="https://$SSH_HOST:$EXT_PORT_LOGIN"
{
echo "End-to-end test $(date '+%d/%m/%Y %H:%M:%S') vanaf $(hostname) ($(hostname -I | awk '{print $1}'))"
echo "Server intern $SERVER_IP, extern via R1 $SSH_HOST"
echo "--- Extern (via Static PAT) ---"
check "flask_app extern      $EXT_APP"          "Called via IP Gateway" curl -s --max-time 5 "$EXT_APP/"
check "flask_app /health     extern"            '"status"'              curl -s --max-time 5 "$EXT_APP/health"
check "login-app extern      $EXT_LOGIN"        "Flask App Login"       curl -sk --max-time 5 "$EXT_LOGIN/"
check "login-app signup ($U) extern"            "aangemaakt"            curl -sk --max-time 5 -X POST -F "username=$U" -F "password=$P" "$EXT_LOGIN/signup"
check "login-app login  ($U) extern"            "Welkom"                curl -sk --max-time 5 -X POST -F "username=$U" -F "password=$P" "$EXT_LOGIN/login"
check "login-app fout wachtwoord geweigerd"     "Ongeldige"             curl -sk --max-time 5 -X POST -F "username=$U" -F "password=fout" "$EXT_LOGIN/login"
echo "--- Intern (op de server) ---"
check "flask_app intern 127.0.0.1"   "Called via IP Gateway" $SSH "curl -s --max-time 5 http://127.0.0.1:$PORT_APP/"
check "flask_app intern $SERVER_IP"  "Called via IP Gateway" $SSH "curl -s --max-time 5 http://$SERVER_IP:$PORT_APP/"
check "login-app intern $SERVER_IP"  "Flask App Login"       $SSH "curl -sk --max-time 5 https://$SERVER_IP:$PORT_LOGIN/"
echo "--- Versies ---"
echo "flask_app:       $(curl -s --max-time 5 "$EXT_APP/health")"
echo "flask_app_login: $(curl -sk --max-time 5 "$EXT_LOGIN/health")"
echo "Gateway-IP dat flask_app ziet: $(curl -s --max-time 5 "$EXT_APP/" | grep -o 'Gateway: [0-9.]*')"
echo "Resultaat: $PASS geslaagd, $FAIL mislukt"
} | tee "$OUT"
echo "Opgeslagen in $OUT"
