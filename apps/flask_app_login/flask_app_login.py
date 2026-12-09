# flask_app_login: login-app met signup/login (HTTPS, poort 5555)
# Gebaseerd op Lab 6.5.10 (Explore the Evolution of Password Methods) en
# https://github.com/yroosel/PythonExperiments/blob/main/flask_app/flask_app_login.py
#
#   v1 = wachtwoord in platte tekst          (ONVEILIG, enkel om te vergelijken)
#   v2 = SHA-256-hash zonder salt            (beter, maar kwetsbaar voor rainbow tables)
#   v3 = salted hash (PBKDF2-HMAC-SHA256)    (VEILIG) + account_created, last_login, num_logins
#
# Webpagina's v3: /signup (account aanmaken), /login, /update (wachtwoord wijzigen), /users
# Alle SQL-queries gebruiken placeholders (?) => beschermd tegen SQL-injectie.
from flask import Flask, request, render_template
import sqlite3
import hashlib
import secrets
import datetime
import os
import socket

app = Flask(__name__)
# In Docker zet je DB_PATH op een volume, zodat gebruikers een nieuwe container overleven
DB_NAME = os.environ.get("DB_PATH", "user.db")
VERSION = "v1.0"
INSTANCE = os.environ.get("INSTANCE", socket.gethostname())
PBKDF2_ITERATIONS = 200_000


@app.context_processor
def add_instance():
    # elke pagina toont welke container antwoordde
    return {"instance": INSTANCE, "db_path": DB_NAME}


def get_db():
    return sqlite3.connect(DB_NAME)


def now():
    return datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def init_db():
    """Maakt de tabellen aan als ze nog niet bestaan (belangrijk bij een nieuwe Docker-container)."""
    db = get_db()
    c = db.cursor()
    c.execute("""CREATE TABLE IF NOT EXISTS USER_PLAIN (
                     USERNAME TEXT PRIMARY KEY, PASSWORD TEXT NOT NULL)""")
    c.execute("""CREATE TABLE IF NOT EXISTS USER_HASH (
                     USERNAME TEXT PRIMARY KEY, HASH TEXT NOT NULL)""")
    c.execute("""CREATE TABLE IF NOT EXISTS USER_SALTED (
                     USERNAME        TEXT PRIMARY KEY,
                     SALT            TEXT NOT NULL,
                     HASH            TEXT NOT NULL,
                     ACCOUNT_CREATED TEXT NOT NULL,
                     LAST_LOGIN      TEXT,
                     NUM_LOGINS      INTEGER NOT NULL DEFAULT 0)""")
    db.commit()
    db.close()


def form_value(name):
    return request.form.get(name, "").strip()


# ==================================================
# HOME + TESTRESET
# ==================================================
@app.route("/")
def home():
    return render_template("index.html", version=VERSION)


@app.route("/health")
def health():
    return {"app": "flask_app_login", "instance": INSTANCE, "status": "ok", "version": VERSION}


@app.route("/delete/all", methods=["GET", "POST", "DELETE"])
def delete_all():
    # GET voor een destructieve actie is niet RESTful: enkel toegelaten om te testen
    db = get_db()
    c = db.cursor()
    for table in ("USER_PLAIN", "USER_HASH", "USER_SALTED"):
        c.execute(f"DELETE FROM {table}")
    db.commit()
    db.close()
    return "All test records deleted\n"


# ==================================================
# V1 — PLATTE TEKST (ONVEILIG)
# ==================================================
@app.route("/signup/v1", methods=["GET", "POST"])
def signup_v1():
    if request.method == "GET":
        return render_template("form.html", title="Signup v1 (plain text)", action="/signup/v1")
    db = get_db()
    try:
        db.execute("INSERT INTO USER_PLAIN (USERNAME, PASSWORD) VALUES (?, ?)",
                   (form_value("username"), form_value("password")))
        db.commit()
        return "V1 signup successful (plaintext password)\n"
    except sqlite3.IntegrityError:
        return "Username already exists\n"
    finally:
        db.close()


@app.route("/login/v1", methods=["GET", "POST"])
def login_v1():
    if request.method == "GET":
        return render_template("form.html", title="Login v1 (plain text)", action="/login/v1")
    db = get_db()
    row = db.execute("SELECT PASSWORD FROM USER_PLAIN WHERE USERNAME = ?",
                     (form_value("username"),)).fetchone()
    db.close()
    if row and row[0] == form_value("password"):
        return "V1 login successful (insecure)\n"
    return "Invalid username or password\n"


# ==================================================
# V2 — HASH ZONDER SALT
# ==================================================
def sha256(password):
    return hashlib.sha256(password.encode()).hexdigest()


@app.route("/signup/v2", methods=["GET", "POST"])
def signup_v2():
    if request.method == "GET":
        return render_template("form.html", title="Signup v2 (SHA-256)", action="/signup/v2")
    db = get_db()
    try:
        db.execute("INSERT INTO USER_HASH (USERNAME, HASH) VALUES (?, ?)",
                   (form_value("username"), sha256(form_value("password"))))
        db.commit()
        return "V2 signup successful (hashed password)\n"
    except sqlite3.IntegrityError:
        return "Username already exists\n"
    finally:
        db.close()


@app.route("/login/v2", methods=["GET", "POST"])
def login_v2():
    if request.method == "GET":
        return render_template("form.html", title="Login v2 (SHA-256)", action="/login/v2")
    db = get_db()
    row = db.execute("SELECT HASH FROM USER_HASH WHERE USERNAME = ?",
                     (form_value("username"),)).fetchone()
    db.close()
    if row and row[0] == sha256(form_value("password")):
        return "V2 login successful (secure)\n"
    return "Invalid username or password\n"


# ==================================================
# V3 — SALTED HASH + ACCOUNTGEGEVENS (de eigenlijke opdracht)
# ==================================================
def salted_hash(password, salt_hex):
    """PBKDF2: hash van (salt + wachtwoord), 200.000 keer herhaald => traag om te kraken."""
    return hashlib.pbkdf2_hmac("sha256", password.encode(), bytes.fromhex(salt_hex),
                               PBKDF2_ITERATIONS).hex()


def check_v3(db, username, password):
    row = db.execute("SELECT SALT, HASH FROM USER_SALTED WHERE USERNAME = ?",
                     (username,)).fetchone()
    # compare_digest vergelijkt in constante tijd (geen timing-aanval mogelijk)
    return row is not None and secrets.compare_digest(row[1], salted_hash(password, row[0]))


@app.route("/signup", methods=["GET", "POST"])
def signup():
    if request.method == "GET":
        return render_template("form.html", title="Account aanmaken", action="/signup")
    username, password = form_value("username"), form_value("password")
    if not username or not password:
        return render_template("result.html", ok=False, message="Gebruikersnaam en wachtwoord zijn verplicht."), 400
    salt = secrets.token_hex(16)               # elke gebruiker krijgt een eigen willekeurige salt
    db = get_db()
    try:
        db.execute("""INSERT INTO USER_SALTED (USERNAME, SALT, HASH, ACCOUNT_CREATED, NUM_LOGINS)
                      VALUES (?, ?, ?, ?, 0)""",
                   (username, salt, salted_hash(password, salt), now()))
        db.commit()
        return render_template("result.html", ok=True, message=f"Account '{username}' aangemaakt.")
    except sqlite3.IntegrityError:
        return render_template("result.html", ok=False, message="Deze gebruikersnaam bestaat al."), 409
    finally:
        db.close()


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "GET":
        return render_template("form.html", title="Inloggen", action="/login")
    username, password = form_value("username"), form_value("password")
    db = get_db()
    try:
        if not check_v3(db, username, password):
            return render_template("result.html", ok=False, message="Ongeldige gebruikersnaam of wachtwoord."), 401
        db.execute("""UPDATE USER_SALTED SET LAST_LOGIN = ?, NUM_LOGINS = NUM_LOGINS + 1
                      WHERE USERNAME = ?""", (now(), username))
        db.commit()
        user = db.execute("""SELECT USERNAME, ACCOUNT_CREATED, LAST_LOGIN, NUM_LOGINS
                             FROM USER_SALTED WHERE USERNAME = ?""", (username,)).fetchone()
        return render_template("result.html", ok=True, message=f"Welkom {username}!", user=user)
    finally:
        db.close()


@app.route("/update", methods=["GET", "POST"])
def update_password():
    if request.method == "GET":
        return render_template("form.html", title="Wachtwoord wijzigen", action="/update", new_password=True)
    username = form_value("username")
    db = get_db()
    try:
        if not check_v3(db, username, form_value("password")):
            return render_template("result.html", ok=False, message="Huidig wachtwoord klopt niet."), 401
        new_pw = form_value("new_password")
        if not new_pw:
            return render_template("result.html", ok=False, message="Nieuw wachtwoord is verplicht."), 400
        salt = secrets.token_hex(16)           # nieuwe salt bij elk nieuw wachtwoord
        db.execute("UPDATE USER_SALTED SET SALT = ?, HASH = ? WHERE USERNAME = ?",
                   (salt, salted_hash(new_pw, salt), username))
        db.commit()
        return render_template("result.html", ok=True, message="Wachtwoord gewijzigd.")
    finally:
        db.close()


@app.route("/users")
def users():
    """Overzicht om te testen. De hash wordt ingekort getoond om te zien dat er geen wachtwoord in staat."""
    db = get_db()
    rows = db.execute("""SELECT USERNAME, ACCOUNT_CREATED, LAST_LOGIN, NUM_LOGINS, SALT, HASH
                         FROM USER_SALTED ORDER BY ACCOUNT_CREATED""").fetchall()
    db.close()
    return render_template("users.html", rows=rows)


if __name__ == "__main__":
    init_db()
    # ssl_context="adhoc" => HTTPS met een zelfgemaakt certificaat (vereist het pakket cryptography)
    app.run(host="0.0.0.0", port=5555, ssl_context="adhoc")
