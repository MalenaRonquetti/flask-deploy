# flask_app: microweb app (Lab 6.2.7), toont gateway-IP, datum en versie
# Pas VERSION aan, push naar GitHub en redeploy om een wijziging te tonen.
from flask import Flask, render_template
import datetime
import os
import socket

VERSION = "v1.1"
# Naam van de container (deploy_docker.sh geeft -e INSTANCE=flask_app_1 mee)
INSTANCE = os.environ.get("INSTANCE", socket.gethostname())

microweb_app = Flask(__name__)


@microweb_app.route("/")
def main():
    return render_template("index.html",
                           datetime_now=datetime.datetime.now(),
                           version=VERSION,
                           server=INSTANCE)


@microweb_app.route("/health")
def health():
    return {"app": "flask_app", "instance": INSTANCE, "status": "ok", "version": VERSION}


if __name__ == "__main__":
    microweb_app.run(host="0.0.0.0", port=5050)
