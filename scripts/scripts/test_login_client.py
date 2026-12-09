# Slide 26: het curl-testscript omgezet naar Python met de requests-library
# Gebruik: python test_client.py [IP]      (de login-app moet draaien)
import re
import html
import sys
import datetime
import requests
import urllib3

urllib3.disable_warnings()                     # geen waarschuwing over het zelfgemaakte certificaat
HOST = sys.argv[1] if len(sys.argv) > 1 else "127.0.0.1"
URL = f"https://{HOST}:5555"
USER = {"username": "malena", "password": "Test123!"}

print("Test gestart:", datetime.datetime.now())


def call(method, path, data=None):
    # curl -X => method, curl -k => verify=False, curl -F => data={...}
    r = requests.request(method, URL + path, data=data, verify=False, timeout=10)
    h1 = re.search(r"<h1[^>]*>(.*?)</h1>", r.text)       # bij HTML-antwoord: enkel de titel tonen
    text = html.unescape(h1.group(1)) if h1 else r.text.strip()
    print(f"{method:6} {path:12} -> {r.status_code}  {text[:80]}")
    return r


call("DELETE", "/delete/all")
call("POST", "/signup/v1", USER)
call("POST", "/login/v1", USER)
call("POST", "/signup/v2", USER)
call("POST", "/login/v2", USER)
call("POST", "/signup", USER)
call("POST", "/login", USER)
call("POST", "/login", {"username": "malena", "password": "fout"})
call("POST", "/update", {**USER, "new_password": "Nieuw456!"})
call("POST", "/login", {"username": "malena", "password": "Nieuw456!"})
