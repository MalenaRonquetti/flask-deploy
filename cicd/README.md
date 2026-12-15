# CI/CD Pipelines & Unit Testing (les 16 december)

| Map / bestand | Opdracht | Uitvoeren |
| --- | --- | --- |
| `sample_deployment.sh` | Preparing Pipelines: bash-script dat sample_app ophaalt, een Dockerfile maakt, image `sample_deployment_image` bouwt, container `sample_deployment_container` start met `--rm`, test en alles logt in `sample_deploy_log` | `mkdir -p ~/cicd && cd ~/cicd && bash ~/flask-deploy/cicd/sample_deployment.sh` |
| `unittest/` | Unit tests voor de rekenmachine `calc.py` | `cd unittest && python3 -m unittest -v test_calc.py` |
| `subnetting/` | Subnetting-script voor 192.168.0.x (input: aantal hosts 2..250) met unit tests | `cd subnetting && python3 subnetting.py 50` en `python3 -m unittest -v test_subnetting.py` |

Op de DEVASC VM met een oude Docker-versie: `BASE_IMAGE=python:3.12-slim-bullseye bash sample_deployment.sh`.
