# flask_app: microweb app (Lab 6.2.7), toont gateway-IP, datum en versie
# Pas VERSION aan, push naar GitHub en redeploy om een wijziging te tonen.
from flask import Flask, render_template
import datetime
import socket

VERSION = "v1.0"

microweb_app = Flask(__name__)


@microweb_app.route("/")
def main():
    return render_template("index.html",
                           datetime_now=datetime.datetime.now(),
                           version=VERSION,
                           server=socket.gethostname())


@microweb_app.route("/health")
def health():
    return {"app": "flask_app", "status": "ok", "version": VERSION}


if __name__ == "__main__":
    microweb_app.run(host="0.0.0.0", port=5050)
