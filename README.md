# Automated Deployment of Flask Applications

Infrastructure & Cloud, les van 9 december 2026. Team 7: Malena Ronquetti

Deze repository deployt twee Flask-applicaties automatisch vanaf de LABVM (DEVASC VM) op een Linux-server (`ubuntu-te`) in CML:

- **voormiddag**: met een Python virtual environment (venv) per app;
- **namiddag**: als Docker-containers.

GitHub is de bron. De LABVM werkt met `git clone` en `git push`. Eén commando op de LABVM laat de server de laatste versie uit GitHub halen, bereidt de server voor en start beide apps.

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
│   ├── _common.sh / _labvm.sh  gedeelde functies (config laden, healthcheck, apt_update, git-update)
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
    ├── demo_evaluatie.md       wat tonen per evaluatiepunt
    └── testresultaten/         uitvoer van test_e2e.sh
```

## IP-plan en poorten

Topologie: CML-lab van de docent (`ThousandEyes_Splunk_CML_Direct_Access_123_PHASE1.yaml`), met de adressen van groep 7. CML Free draait in VMware Workstation, met de netwerkadapter op **NAT (VMnet8)**.

| Toestel | Interface | IP-adres | Rol |
| --- | --- | --- | --- |
| Windows-laptop | VMnet8 | 192.168.132.1 | Host; de LABVM (VirtualBox NAT) gaat via deze laptop naar R1 |
| VMware NAT | - | 192.168.132.2 | Gateway en DNS van het externe netwerk |
| CML-VM | - | 192.168.132.128 | CML Free (webinterface) |
| router-1 (R1) | Ethernet0/0 (outside) | 192.168.132.100/24 | Extern adres, Static PAT; MAC 0050.5600.0777 |
| router-1 (R1) | Ethernet0/1 (inside) | 10.123.7.250/24 | Gateway intern netwerk |
| SW2 | VLAN1 | 10.123.7.251/24 | L2-switch intern |
| client-1 (Alpine) | eth0 | 10.123.7.253/24 | Interne testclient |
| ubuntu-te | ens2 | 10.123.7.254/24 | Linux-server, gateway 10.123.7.250, DNS 192.168.132.2 |

| Extern (R1) | Intern (server) | Container | Dienst |
| --- | --- | --- | --- |
| 192.168.132.100:2222 | 10.123.7.254:22 | - | SSH voor de deployment |
| 192.168.132.100:50505 | 10.123.7.254:5050 | 5050 | flask_app |
| 192.168.132.100:55555 | 10.123.7.254:5555 | 5555 | flask_app_login |

Extern gebruiken we 50505 en 55555, omdat R1 poort 5050 en 5555 zelf reserveert (`%Port is being used by system`).

## Netwerkpad

```
Externe client (Windows / LABVM)
   │ http://192.168.132.100:50505
   ▼
R1 Ethernet0/0  ── Static PAT: bestemming 192.168.132.100:50505 → 10.123.7.254:5050
   ▼
R1 Ethernet0/1 → SW2 → ubuntu-te ens2 :5050
   ▼  (Docker port mapping -p 5050:5050: iptables-DNAT naar het docker0-netwerk)
container flask_app :5050  →  Flask
```

Het antwoord volgt dezelfde weg terug. R1 vertaalt het bronadres 10.123.7.254:5050 dan weer naar 192.168.132.100:50505.

Uitgaand verkeer van de server (apt, git, pip, docker pull) gebruikt **Dynamic NAT (PAT)**: alle interne adressen (access-list 1 = 10.123.7.0/24) delen het IP van Ethernet0/0, elk met een eigen bronpoort.

Static PAT verandert alleen de bestemming. Daarom toont flask_app als gateway-IP 192.168.132.1: de Windows-laptop waarlangs de LABVM naar buiten gaat.

---

## Voormiddag: deployment met venv

### Stap 1: voorbereiding en test op de LABVM

```bash
cd ~/flask-deploy
bash scripts/run_local.sh venv        # beide apps in een eigen venv
# browser: http://127.0.0.1:5050  en  https://127.0.0.1:5555 (certificaatwaarschuwing accepteren)
python3 scripts/test_login_client.py  # signup, login, fout wachtwoord, wachtwoord wijzigen
bash scripts/run_local.sh stop
```

### Stap 2: GitHub-repository (met git)

1. Op github.com: een **public** repository `flask-deploy`, en een **Personal access token (classic)** met scope `repo` (Settings → Developer settings → Personal access tokens). Bij `git push` is je wachtwoord dat token.
2. De eerste versie van de bestanden is één keer via de website geüpload.
3. Op de LABVM werken we daarna alleen met git:

```bash
git config --global user.name "Malena Ronquetti"
git config --global user.email "jouw@email"
git config --global credential.helper store     # token maar één keer typen
git clone https://github.com/MalenaRonquetti/flask-deploy.git
cd flask-deploy
```

Elke wijziging gaat naar GitHub met:

```bash
bash scripts/push.sh "korte beschrijving"       # git add -A, git commit, git push
```

`.gitignore` houdt venv's (`.local/`), logs en databases uit de repository. De repository bevat geen wachtwoorden of tokens. Public is nodig zodat de server zonder token kan clonen.

### Stap 3: prep-script

`scripts/prep_venv.sh` draait op de server en doet het volgende:

1. Het wacht tot cloud-init klaar is.
2. Het installeert `python3`, `python3-venv`, `python3-pip`, `git` en `curl` als ze ontbreken.
3. Het maakt `/data/flask/{venv,logs,run,db}` aan.
4. Het maakt per app een venv en installeert de dependencies uit `requirements.txt`.

Het script mag meermaals uitgevoerd worden: wat al bestaat, slaat het over.

### Stap 4: netwerkinfrastructuur

1. De CML-VM staat in VMware op **NAT (VMnet8)**. Host-only (VMnet1) heeft geen internet.
2. Config van router-1: zie `network/R1_nat_pat.txt` (interfaces, default route naar 192.168.132.2, Dynamic PAT, Static PAT).
3. ubuntu-te: adres, gateway en DNS staan in netplan (`/etc/netplan/*.yaml`): 10.123.7.254/24, via 10.123.7.250, DNS 192.168.132.2.
4. Controle: op R1 `show ip nat translations` en `ping 8.8.8.8`; op ubuntu-te de commando's uit `network/ubuntu-te_check.sh`.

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

1. Het waarschuwt als er lokale wijzigingen zijn die nog niet op GitHub staan, en toont de commit op GitHub.
2. SSH naar `192.168.132.100:2222` (Static PAT naar `ubuntu-te:22`).
3. De eerste keer `git clone`, daarna `git fetch` en `git reset --hard origin/main`. De server staat dan op dezelfde commit als GitHub.
4. Het voert `prep_venv.sh` uit.
5. Het voert `start_venv.sh` uit. Dat script stopt de oude processen, start beide apps met de Python uit hun venv (`nohup setsid`, zodat ze blijven draaien na het sluiten van SSH) en controleert `/health`.

### Stap 6: end-to-end testing

```bash
bash scripts/test_e2e.sh
bash scripts/push.sh "testresultaten venv"
```

Het script test extern via R1 (beide apps, signup, login, fout wachtwoord) en intern op de server (127.0.0.1 en 10.123.7.254). Het resultaat komt in `docs/testresultaten/`.

Vanaf client-1 (Alpine, interne client):

```sh
wget -qO- http://10.123.7.254:5050
```

---

## Namiddag: deployment met Docker

### Stap 1: voorbereiding en test op de LABVM

```bash
bash scripts/run_local.sh docker      # bouwt 2 images en start 2 containers
docker image ls; docker container ls
bash scripts/run_local.sh stop
```

De DEVASC VM heeft een oude Docker-versie. Daarop geeft `python:3.12-slim` de fout `can't start new thread`. Daarom is het basisimage een parameter (`ARG BASE_IMAGE`): `run_local.sh` bouwt op de LABVM met `python:3.12-slim-bullseye`, de server gebruikt `python:3.12-slim`.

### Stap 2: GitHub-repository

Elke app heeft een eigen `Dockerfile` en `.dockerignore`:

- **Startimage**: `ARG BASE_IMAGE=python:3.12-slim` + `FROM ${BASE_IMAGE}`.
- **Bouwen**: eerst `requirements.txt` kopiëren en `pip install` uitvoeren, dan pas de code. Zo blijft de pip-laag in de cache als enkel de code wijzigt.
- **`EXPOSE`** documenteert de poort. Publiceren gebeurt met `-p` bij `docker run`.
- **Login-app**: `ENV DB_PATH=/data/user.db`. `deploy_docker.sh` koppelt `/data/flask/db` van de server als volume aan `/data`. Zo blijven de gebruikers bewaard als de container vervangen wordt.
- **`.dockerignore`**: houdt venv's, `__pycache__` en databases uit het image.

### Stap 3: prep-script

`scripts/prep_docker.sh` doet het volgende:

1. Het maakt de folders aan.
2. Het installeert Docker (`docker.io`) als het nog niet aanwezig is.
3. Het voert `systemctl enable` en `systemctl start docker` uit.
4. Het controleert met `systemctl is-active`, `systemctl is-enabled` en `docker info`.

Extra controle: `sudo docker run --rm hello-world`.

### Stap 4: netwerkinfrastructuur

Dezelfde NAT- en PAT-configuratie als in de voormiddag. Nieuw is de **Docker port mapping**: `-p 5050:5050` en `-p 5555:5555` (serverpoort:containerpoort). Controle:

```bash
sudo docker container ls                 # PORTS: 0.0.0.0:5050->5050/tcp
sudo iptables -t nat -L DOCKER -n        # DNAT tcp dpt:5050 to:172.17.0.x:5050
```

### Stap 5: deployment automatiseren (vanaf de LABVM)

```bash
bash scripts/deploy_docker_remote.sh
```

Het script doet het volgende:

1. Het haalt de laatste versie uit GitHub op de server.
2. Het voert `prep_docker.sh` uit.
3. Het voert `deploy_docker.sh` uit. Dat script stopt de venv-versie (zelfde poorten) en bouwt `flask_app:latest` en `flask_app_login:latest`. Het verwijdert de oude containers (`docker rm -f`) en start nieuwe containers met `--restart unless-stopped` en de juiste poorten. Daarna controleert het `/health`.

### Stap 6: end-to-end testing en redeployment

```bash
bash scripts/test_e2e.sh
bash scripts/push.sh "testresultaten docker"
```

Een wijziging deployen via git:

```bash
sed -i 's/VERSION = "v1.0"/VERSION = "v1.1"/' apps/flask_app/flask_app.py
git diff
bash scripts/push.sh "flask_app v1.1"
bash scripts/deploy_docker_remote.sh
bash scripts/test_e2e.sh                 # versieregel: "version":"v1.1"
```

De pagina `http://192.168.132.100:50505` toont dan "Versie: v1.1". Gebruikers die vóór de wijziging aangemaakt werden, kunnen nog inloggen dankzij het volume.

---

## Testresultaten

| Test | Venv | Docker |
| --- | --- | --- |
| flask_app in LABVM | OK | OK |
| flask_app_login signup/login in LABVM | OK | OK |
| Server heeft internet (Dynamic PAT): `curl -I https://github.com` | OK | OK |
| flask_app intern (client-1 en server) | OK | OK |
| flask_app_login intern (server) | OK | OK |
| flask_app extern (192.168.132.100:50505) | OK | OK |
| flask_app_login extern, signup en login (192.168.132.100:55555) | OK | OK |
| Redeployment na wijziging op GitHub | OK | OK |

De volledige uitvoer staat in `docs/testresultaten/`.

## Problemen die we tegenkwamen

| Probleem | Oorzaak | Oplossing |
| --- | --- | --- |
| ubuntu-te stond op 10.123.0.254, gateway 10.123.0.1 | Standaardadressen van het lab, niet die van groep 7 | Netplan aangepast: 10.123.7.254/24 via 10.123.7.250 |
| R1 en ubuntu-te geen internet | De CML-VM stond op VMware host-only (VMnet1) | CML-VM op VMware NAT (VMnet8); R1 extern 192.168.132.100, default route naar 192.168.132.2 |
| R1 kreeg ARP-antwoord van 192.168.132.2, maar geen internet | VMware NAT laat het IOL-MAC (aabb.cc00.0200) niet door | `mac-address 0050.5600.0777` (VMware-prefix) op Ethernet0/0 |
| `ping 8.8.8.8` werkte, `ping github.com` niet | Schoolnetwerk blokkeert DNS naar 1.1.1.1 en 8.8.8.8 (zichtbaar in `show ip nat translations`: alleen udp/53) | DNS 192.168.132.2 (DNS-proxy van VMware) in netplan; client-1: `/etc/resolv.conf` |
| `%Port is being used by system` bij Static PAT | R1 gebruikt poort 5050 en 5555 zelf | Extern 50505 en 55555 |
| `apt update`: `NO_PUBKEY` voor download.docker.com | cloud-init voegde de Docker-bron toe toen de server nog geen internet had | Functie `apt_update` verwijdert de kapotte bron en probeert opnieuw |
| `git push`: `Password authentication is not supported` | GitHub aanvaardt geen wachtwoord meer | Personal access token als wachtwoord |
| Venv's kwamen in een commit | `.gitignore` ontbrak in de upload (bestand met een punt) | `.gitignore` aangemaakt, commit ongedaan met `git reset --soft HEAD~1` |
| `RuntimeError: can't start new thread` bij `docker build` op de LABVM | Oude Docker op de DEVASC VM blokkeert een systeemfunctie van nieuwe images | Basisimage als parameter; op de LABVM `python:3.12-slim-bullseye` |
| `no space left on device` bij `docker build` op de server | Systeemschijf van ubuntu-te (2,9 GB) vol | `/var/lib/docker` en `/var/lib/containerd` als bind mount op de datadisk `/data` (5,9 GB), in `/etc/fstab` |
| client-1 `Host is unreachable` na herstart | Alpine zette zijn oude adres terug | `/etc/network/interfaces` aangepast en `lbu commit` |

## Problemen oplossen

| Probleem | Controle | Oplossing |
| --- | --- | --- |
| `deploy_*.sh`: geen SSH | `ssh -p 2222 cisco@192.168.132.100` | Static PAT voor poort 22 op R1; `setup_ssh_key.sh` uitvoeren |
| apt/git/pip op de server faalt | `curl -I https://github.com` op ubuntu-te | Default route en PAT op R1; `show ip nat translations`; DNS 192.168.132.2 |
| `Could not get lock /var/lib/dpkg` | `cloud-init status` | Wachten; het prep-script wacht al tot cloud-init klaar is |
| App start niet (venv) | `cat /data/flask/logs/<app>.log` | Meestal een ontbrekende dependency of een bezette poort |
| Container start niet | `sudo docker logs flask_app_login` | Logs lezen, opnieuw `deploy_docker_remote.sh` |
| `Address already in use` | `ss -tlnp \| grep 5050` | `stop_venv.sh` of `docker rm -f <naam>` |
| LABVM bereikt 192.168.132.100 niet meer | `arp -a` op Windows | Windows onthoudt het oude MAC van R1: `arp -d *` (cmd als administrator) |

## Reflectie

Zie [docs/reflectie.md](docs/reflectie.md).
