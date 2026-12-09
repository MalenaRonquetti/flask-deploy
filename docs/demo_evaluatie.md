# Demo voor de evaluatie: wat tonen per punt

## Voormiddag (venv), 40 punten

| # | Punten | Wat tonen |
| --- | --- | --- |
| 1 | 4 | `bash scripts/run_local.sh venv`, browser op :5050 en :5555, signup + login (of `python3 scripts/test_login_client.py`) |
| 2 | 5 | GitHub-pagina: `apps/` met code, `requirements.txt` per app, `deploy.conf`, `README.md` |
| 3 | 7 | `scripts/prep_venv.sh` uitleggen + uitvoer van de deployment (stap 1/4 tot 4/4) op de server |
| 4 | 6 | R1: `show ip nat translations`, `show ip route`; ubuntu-te: `ping 8.8.8.8` (PAT); LABVM: `curl http://192.168.132.100:50505` (Static PAT) |
| 5 | 12 | `bash scripts/deploy_venv.sh`: één commando, commit-hash van GitHub zichtbaar, apps gestart, healthchecks OK |
| 6 | 6 | `bash scripts/test_e2e.sh` (extern + intern), client-1: `wget -qO- http://10.123.7.254:5050`, README-tabel ingevuld |

## Namiddag (Docker), 40 punten

| # | Punten | Wat tonen |
| --- | --- | --- |
| 1 | 5 | `bash scripts/run_local.sh docker`: 2 Dockerfiles, `docker image ls`, `docker container ls` |
| 2 | 4 | GitHub: Dockerfiles, `.dockerignore`, aangepaste README |
| 3 | 5 | `prep_docker.sh` uitvoer: `systemctl is-active docker` = active, `is-enabled` = enabled, `docker info` |
| 4 | 6 | NAT/PAT zoals voormiddag + `docker container ls` kolom PORTS `0.0.0.0:5050->5050/tcp` |
| 5 | 12 | `bash scripts/deploy_docker_remote.sh`: GitHub-update, build, oude containers verwijderd, nieuwe gestart |
| 6 | 8 | `test_e2e.sh`; VERSION naar v1.1, push, redeploy, nieuwe versie zichtbaar in browser en test |

## Inzicht, 20 punten

Antwoorden in `docs/reflectie.md`. Oefen vooral het netwerkpad (vraag 4) hardop: client → R1 Static PAT → serverpoort → containerpoort → Flask.
