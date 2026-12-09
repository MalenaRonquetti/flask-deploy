# Herstel na een wipe: alles weer up and running met één script

## Wat er na een wipe overblijft

Na een wipe is ubuntu-te **kaal**. cloud-init (de config in CML) zet alleen wat nodig is om de server te bereiken:

- netwerk: 10.123.7.254/24, gateway 10.123.7.250, DNS 192.168.132.2;
- gebruiker `cisco` / `cisco`, met de SSH-sleutel van de LABVM;
- de datadisk `/dev/vdb` op `/data`.

Er staat geen Docker, geen git-clone en geen app op de server. `ls -l ~` toont `total 0`.

## Eén script

```bash
bash scripts/rebuild_all.sh          # Docker: 2 containers per app
bash scripts/rebuild_all.sh venv     # of: 1 venv per app
bash scripts/rebuild_all.sh -y       # zonder te wachten op Enter
```

| Stap | Wat het script doet |
| --- | --- |
| 1 | `git pull` van de lokale repo |
| 2 | Wachten tot router-1 (192.168.132.100) antwoordt |
| 3 | Oude host key vergeten (gewipete server = nieuwe key), wachten op SSH (Static PAT 2222) |
| 4 | Wachten tot cloud-init klaar is |
| - | **Toestand VOOR**: `ls -l ~`, inhoud `/data`, git/docker/venv aanwezig of niet, containers, schijven. Het script wacht op **Enter**: zo toon je eerst dat alles gewiped is |
| 5 | Deployment: laatste versie uit GitHub, prep-script (software, folders, Docker-opslag op `/data`, Docker-service), images bouwen, containers starten |
| 6 | End-to-end test, daarna **toestand NA**: `ls -l ~` toont `flask -> /data/flask`, en de containers |

## Twee containers per app, één database

`deploy_docker.sh` start per app twee containers uit **hetzelfde image** (`REPLICAS="2"` in `deploy.conf`):

| Container | Serverpoort | Extern (R1) | Database |
| --- | --- | --- | --- |
| flask_app_1 | 5050 | 192.168.132.100:50505 | - |
| flask_app_2 | 5051 | 192.168.132.100:50506 | - |
| flask_app_login_1 | 5555 | 192.168.132.100:55555 | `/data/flask/db/user.db` |
| flask_app_login_2 | 5556 | 192.168.132.100:55556 | `/data/flask/db/user.db` (dezelfde) |

Beide login-containers koppelen dezelfde map van de server als volume (`-v /data/flask/db:/data`). Een gebruiker die je op container 1 aanmaakt, kan dus inloggen op container 2. Elke pagina toont onderaan welke container antwoordde.

Zelf testen:

1. `https://192.168.132.100:55555/signup`: account aanmaken (container `flask_app_login_1`).
2. `https://192.168.132.100:55556/login`: inloggen met hetzelfde account (container `flask_app_login_2`). Dat lukt: zelfde database.
3. `https://192.168.132.100:55556/users`: de gebruiker staat in de lijst.

`test_e2e.sh` test dit ook automatisch ("login op container 2 (zelfde database)").

## Eenmalig instellen in CML

1. Op de LABVM: `bash scripts/make_cloud_init.sh`, daarna `bash scripts/push.sh "cloud-init"`.
2. ubuntu-te: **Stop**, **Wipe**, tabblad **Config**: `user-data` = `network/cml/ubuntu-te_user-data.yaml`, `network-config` = `network/cml/ubuntu-te_network-config.yaml`, **Save**.
3. router-1: de twee nieuwe Static PAT-regels toevoegen (zie `network/R1_nat_pat.txt`), of wipen en `network/cml/router-1_ios_config.txt` als config.

## Demo voor de docent

1. ubuntu-te: **Stop**, **Wipe**, **Start**.
2. Op de LABVM: `bash scripts/rebuild_all.sh`.
3. Bij "Toestand VOOR": tonen dat de server leeg is (`total 0`, geen docker, geen git-clone).
4. **Enter**: de deployment loopt.
5. Op het einde: alle tests `PASS`, `ls -l ~` toont de deployment, en `docker ps` toont 4 containers.
