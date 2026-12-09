# Herstel na een wipe: alles weer up and running met één script

Na een wipe van ubuntu-te (of van het hele lab) staat alles weer klaar met:

```bash
bash scripts/rebuild_all.sh          # apps als Docker-containers
bash scripts/rebuild_all.sh venv     # of: apps in een venv
```

Dat werkt omdat de configuratie van elke node in CML zelf staat (infrastructure as code). Een gewipete node start opnieuw op met die configuratie.

## Hoe het werkt

| Onderdeel | Waar | Wat het automatisch doet |
| --- | --- | --- |
| router-1 | CML Config: `network/cml/router-1_ios_config.txt` | IP-adressen, VMware-MAC, default route, Dynamic PAT, Static PAT |
| SW2 | CML Config: `network/cml/SW2_ios_config.txt` | VLAN1 10.123.7.251, gateway 10.123.7.250 |
| client-1 | CML Config: `network/cml/client-1_node.cfg` | 10.123.7.253, gateway 10.123.7.250, DNS 192.168.132.2 |
| ubuntu-te | CML Config: `network-config` | 10.123.7.254, gateway 10.123.7.250, DNS 192.168.132.2 |
| ubuntu-te | CML Config: `user-data` (cloud-init) | Datadisk op /data, Docker-opslag op /data, SSH-sleutel van de LABVM, software (git, venv, docker.io), apps uit GitHub halen en als containers starten |
| LABVM | `scripts/rebuild_all.sh` | Wacht op router-1, SSH en cloud-init, deployt de laatste versie uit GitHub en test end-to-end |

`rebuild_all.sh` doet deze zes stappen:

1. `git pull` van de lokale repo.
2. Wachten tot router-1 (192.168.132.100) antwoordt.
3. De oude host key van de server vergeten (een gewipete server heeft een nieuwe), en wachten tot SSH (poort 2222) open is. Staat de sleutel van de LABVM nog niet op de server, dan zet het script hem er eenmalig op (wachtwoord `cisco`).
4. Wachten tot cloud-init op ubuntu-te klaar is.
5. `deploy_docker_remote.sh` (of `deploy_venv.sh`).
6. `test_e2e.sh`.

## Eenmalig instellen

1. Op de LABVM: `bash scripts/make_cloud_init.sh`. Het script maakt `network/cml/ubuntu-te_user-data.yaml`, met de SSH-sleutel van de LABVM en de repo-URL ingevuld. Push dat bestand: `bash scripts/push.sh "cloud-init voor ubuntu-te"`.
2. In CML de node stoppen en **Wipe** kiezen. Alleen bij een gewipete node kan je de configuratie aanpassen.
3. Tabblad **Config** van de node, configuratiebestand kiezen in de lijst, de inhoud vervangen door het bestand uit `network/cml/`, **Save**:
    - ubuntu-te: `user-data` = `ubuntu-te_user-data.yaml`, `network-config` = `ubuntu-te_network-config.yaml`
    - router-1 en SW2: `ios_config.txt`
    - client-1: `node.cfg`
4. De nodes starten.

Vanaf dan: na elke wipe de nodes starten en `bash scripts/rebuild_all.sh` uitvoeren.

## Test

1. ubuntu-te stoppen, **Wipe**, starten.
2. Op de LABVM: `bash scripts/rebuild_all.sh`.
3. Resultaat: 9 keer `PASS`. De gebruikers van de login-app zijn wel weg, want de datadisk werd mee gewiped.

Een eerste boot met cloud-init duurt enkele minuten (pakketten installeren, images bouwen). Het verloop zie je op de server in `/data/flask/logs/autodeploy.log` en met `cloud-init status`.
