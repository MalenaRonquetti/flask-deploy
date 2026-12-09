# Automated Deployment of Flask Applications

Infrastructure & Cloud, les van 9 december 2026. Team: _(namen invullen)_

Deze repository deployt twee Flask-applicaties automatisch vanaf de LABVM op een Linux-server (`ubuntu-te`) in CML:

- **voormiddag**: met een Python virtual environment (venv) per app;
- **namiddag**: als Docker-containers.

Eén commando op de LABVM haalt de laatste versie uit GitHub op de server, bereidt de server voor en start beide apps.

| App | Map | Poort | Protocol | Functie |
| --- | --- | --- | --- | --- |
| flask_app | `apps/flask_app` | 5050 | http | Microweb app (Lab 6.2.7): gateway-IP, datum, versie |
| flask_app_login | `apps/flask_app_login` | 5555 | https (zelfondertekend) | Signup, login, wachtwoord wijzigen, salted hash (Lab 6.5.10) |

## Structuur

```
flask-deploy/
├── deploy.conf                 alle instellingen (IP's, poorten, mappen, repo-URL)
├── apps/
│   ├── flask_app/              code, templates, static, requirements.txt, Dockerfile, .dockerignore
│   └── flask_app_login/        idem
├── scripts/
│   ├── run_local.sh            LABVM: beide apps lokaal testen (venv of docker)
│   ├── setup_ssh_key.sh        LABVM: eenmalig, SSH zonder wachtwoord naar de server
│   ├── push.sh                 LABVM: git add, commit en push naar GitHub
│   ├── deploy_venv.sh          LABVM: volledige deployment met venv     (voormiddag)
│   ├── deploy_docker_remote.sh LABVM: volledige deployment met Docker   (namiddag)
│   ├── test_e2e.sh             LABVM: end-to-end tests, bewaart resultaat in docs/testresultaten/
│   ├── test_login_client.py    LABVM: test van de login-app met de requests-library
│   ├── prep_venv.sh            server: software, folders, venv's, dependencies
│   ├── start_venv.sh           server: oude processen stoppen, apps starten in hun venv
│   ├── stop_venv.sh            server: apps in venv stoppen
│   ├── prep_docker.sh          server: folders, Docker installeren, service starten en controleren
│   └── deploy_docker.sh        server: images bouwen, oude containers vervangen, nieuwe starten
├── network/
│   ├── R1_nat_pat.txt          router-1: Dynamic NAT (PAT) en Static PAT
│   └── ubuntu-te_check.sh      controle van netwerk en internet op de server
└── docs/
    ├── reflectie.md            antwoorden op de reflectievragen
    └── testresultaten/         uitvoer van test_e2e.sh
```

## IP-plan en poorten

Topologie: CML-lab van de docent (`ThousandEyes_Splunk_CML_Direct_Access_123_PHASE1.yaml`).

| Toestel | Interface | IP-adres | Rol |
| --- | --- | --- | --- |
| LABVM | - | 192.168.132.x (VMware NAT) | Beheer en externe client |
| router-1 (R1) | Ethernet0/0 (outside) | 192.168.132.100/24 | Extern adres, Static PAT |
| router-1 (R1) | Ethernet0/1 (inside) | 10.123.7.250/24 | Gateway intern netwerk |
| SW2 | VLAN1 | 10.123.7.251/24 | L2-switch intern |
| client-1 (Alpine) | eth0 | 10.123.7.253/24 | Interne client |
| ubuntu-te | ens2 | 10.123.7.254/24 | Linux-server met de apps |

| Extern (R1) | Intern (server) | Container | Dienst |
| --- | --- | --- | --- |
| 192.168.132.100:2222 | 10.123.7.254:22 | - | SSH voor de deployment |
| 192.168.132.100:50505 | 10.123.7.254:5050 | 5050 | flask_app |
| 192.168.132.100:55555 | 10.123.7.254:5555 | 5555 | flask_app_login |

**Pas deze adressen aan als jullie externe netwerk anders is.** Doe dat in `deploy.conf` en `network/R1_nat_pat.txt`.

## Netwerkpad

```
Externe client (LABVM)
   │ http://192.168.132.100:50505
   ▼
R1 Ethernet0/0  ── Static PAT: bestemming 192.168.132.100:50505 → 10.123.7.254:5050
   ▼
R1 Ethernet0/1 → SW2 → ubuntu-te ens2 :5050
   ▼  (Docker port mapping -p 5050:5050: iptables/DNAT naar het docker0-netwerk)
container flask_app :5050  →  Flask
```

Het antwoord volgt dezelfde weg terug. R1 vertaalt het bronadres 10.123.7.254:5050 dan weer naar 192.168.132.100:50505.

Uitgaand verkeer van de server (apt, git, pip, docker pull) gebruikt **Dynamic NAT (PAT)**: alle interne adressen delen het IP 192.168.132.100, elk met een eigen bronpoort.

---

## Voormiddag: deployment met venv

### Stap 1: voorbereiding op de LABVM

```bash
cd ~/flask-deploy                     # de repo uit stap 2
bash scripts/run_local.sh venv        # beide apps in een eigen venv
# browser: http://127.0.0.1:5050  en  https://127.0.0.1:5555 (certificaatwaarschuwing accepteren)
python3 scripts/test_login_client.py  # signup, login, fout wachtwoord, wachtwoord wijzigen
bash scripts/run_local.sh stop
```

### Stap 2: GitHub-repository (met git)

Eenmalig op github.com: maak een lege **public** repository `flask-deploy` (zonder README) en een **Personal access token (classic)** met scope `repo` (Settings → Developer settings → Personal access tokens). Bij `git push` is je wachtwoord dat token.

Op de LABVM, in de uitgepakte map:

```bash
git config --global user.name "Malena Ronquetti"
git config --global user.email "jouw@email"
git config --global credential.helper store     # token maar één keer typen
git init
git checkout -b main                             # (git init -b werkt niet op de oude git van de DEVASC VM)
git add -A
git commit -m "Flask deployment: apps, scripts, README"
git remote add origin https://github.com/MalenaRonquetti/flask-deploy.git
git push -u origin main                          # gebruikersnaam + token
```

Daarna stuur je elke wijziging naar GitHub met:

```bash
bash scripts/push.sh "korte beschrijving"
```

De repository bevat geen wachtwoorden. Public is nodig zodat de server zonder token kan clonen.

### Stap 3: prep-script

`scripts/prep_venv.sh` draait op de server en doet het volgende:

1. Het wacht tot cloud-init klaar is.
2. Het installeert `python3`, `python3-venv`, `python3-pip`, `git` en `curl` als ze ontbreken.
3. Het maakt `/data/flask/{venv,logs,run,db}` aan.
4. Het maakt per app een venv en installeert de dependencies uit `requirements.txt`.

Het script mag meermaals uitgevoerd worden: wat al bestaat, slaat het over.

### Stap 4: netwerkinfrastructuur

1. Importeer het CML-lab en start alle nodes.
2. Plak `network/R1_nat_pat.txt` in de console van router-1. Pas eerst de default route aan naar de gateway van het externe netwerk.
3. Controleer op R1 met `show ip nat translations` en `ping 8.8.8.8`.
4. Controleer op ubuntu-te (console, `cisco`/`cisco`) met `bash` en de commando's uit `network/ubuntu-te_check.sh`.

### Stap 5: deployment automatiseren (vanaf de LABVM)

Eenmalig:

```bash
bash scripts/setup_ssh_key.sh         # wachtwoord: cisco
```

Daarna is elke deployment één commando:

```bash
bash scripts/deploy_venv.sh
```

Wat het doet, zonder manuele tussenstappen:

1. SSH naar `192.168.132.100:2222`. Dat is Static PAT naar `ubuntu-te:22`.
2. De eerste keer `git clone`, daarna `git fetch` en `git reset --hard origin/main`. Zo staat altijd de laatste versie op de server.
3. Het voert `prep_venv.sh` uit.
4. Het voert `start_venv.sh` uit. Dat script stopt de oude processen, start beide apps met de Python uit hun venv (`nohup setsid`, zodat ze blijven draaien na het sluiten van SSH) en controleert `/health`.

### Stap 6: end-to-end testing

```bash
bash scripts/test_e2e.sh
```

Het script test extern via R1 (beide apps, signup, login, fout wachtwoord) en intern op de server (127.0.0.1 en 10.123.7.254). Het resultaat komt in `docs/testresultaten/`.

Vanaf client-1 (Alpine, interne client):

```sh
wget -qO- http://10.123.7.254:5050
wget --no-check-certificate -qO- https://10.123.7.254:5555
```

---

## Namiddag: deployment met Docker

### Stap 1: voorbereiding op de LABVM

```bash
bash scripts/run_local.sh docker      # bouwt 2 images en start 2 containers
docker image ls; docker container ls
bash scripts/run_local.sh stop
```

### Stap 2: GitHub-repository

Elke app heeft een eigen `Dockerfile` en `.dockerignore`:

- **Startimage**: `python:3.12-slim`.
- **Bouwen**: eerst `requirements.txt` kopiëren en `pip install` uitvoeren, dan pas de code. Zo blijft de pip-laag in de cache als enkel de code wijzigt.
- **Login-app**: zet `DB_PATH=/data/user.db`. `deploy_docker.sh` koppelt `/data/flask/db` van de server als volume aan `/data`. Zo blijven de gebruikers bewaard als de container vervangen wordt.
- **`.dockerignore`**: houdt venv's, `__pycache__` en databases uit het image.

### Stap 3: prep-script

`scripts/prep_docker.sh` doet het volgende:

1. Het maakt de folders aan.
2. Het installeert Docker (`docker.io`) als het nog niet aanwezig is. Het CML-lab probeert Docker al via cloud-init te installeren, maar dat lukt alleen als PAT al werkte bij het opstarten.
3. Het voert `systemctl enable` en `systemctl start docker` uit.
4. Het controleert met `systemctl is-active` en `docker info`.

### Stap 4: netwerkinfrastructuur

Dezelfde NAT- en PAT-configuratie als in de voormiddag. Nieuw is de **Docker port mapping**: `-p 5050:5050` en `-p 5555:5555` (serverpoort:containerpoort).

### Stap 5: deployment automatiseren (vanaf de LABVM)

```bash
bash scripts/deploy_docker_remote.sh
```

Het script doet het volgende:

1. Het haalt de laatste versie uit GitHub op de server.
2. Het voert `prep_docker.sh` uit.
3. Het voert `deploy_docker.sh` uit. Dat script stopt de venv-versie, bouwt `flask_app:latest` en `flask_app_login:latest`, verwijdert de oude containers (`docker rm -f`) en start nieuwe containers met `--restart unless-stopped` en de juiste poorten. Daarna controleert het `/health`.

### Stap 6: end-to-end testing en redeployment

```bash
bash scripts/test_e2e.sh
```

Een wijziging tonen:

1. Verander `VERSION = "v1.0"` in `apps/flask_app/flask_app.py` naar `"v1.1"` (`nano apps/flask_app/flask_app.py`).
2. Voer `bash scripts/push.sh "flask_app v1.1"` uit (git add, commit en push).
3. Voer `bash scripts/deploy_docker_remote.sh` uit.
4. Voer `bash scripts/test_e2e.sh` uit. De versieregel toont `v1.1`, en ook de pagina in de browser.

---

## Testresultaten

| Test | Venv | Docker |
| --- | --- | --- |
| flask_app in LABVM | | |
| flask_app_login signup/login in LABVM | | |
| Server heeft internet (PAT): `ping 8.8.8.8` | | |
| flask_app intern (client-1 / server) | | |
| flask_app_login intern | | |
| flask_app extern (LABVM → 192.168.132.100:50505) | | |
| flask_app_login extern (LABVM → 192.168.132.100:55555) | | |
| Redeployment na wijziging op GitHub | | |

De volledige uitvoer staat in `docs/testresultaten/`.

## Problemen oplossen

| Probleem | Controle | Oplossing |
| --- | --- | --- |
| `deploy_*.sh`: geen SSH | `ssh -p 2222 cisco@192.168.132.100` | Static PAT voor poort 22 op R1; `setup_ssh_key.sh` uitvoeren |
| apt/git/pip op de server faalt | `ping 8.8.8.8` op ubuntu-te | Default route en PAT op R1; `show ip nat translations` |
| `Could not get lock /var/lib/dpkg` | `cloud-init status` | Wachten; het prep-script wacht al tot cloud-init klaar is |
| App start niet (venv) | `cat /data/flask/logs/<app>.log` | Meestal een ontbrekende dependency of een bezette poort |
| Container start niet | `sudo docker logs flask_app_login` | Logs lezen, opnieuw `deploy_docker_remote.sh` |
| `Address already in use` | `ss -tlnp \| grep 5050` | `stop_venv.sh` of `docker rm -f <naam>` |
| Docker: `permission denied` | `groups` | Het script gebruikt dan zelf `sudo`; opnieuw inloggen activeert de docker-groep |

## Reflectie

Zie [docs/reflectie.md](docs/reflectie.md).
