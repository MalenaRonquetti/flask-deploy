# Reflectie: venv versus Docker

## 1. Wat zijn de verschillen tussen een virtual environment en een container?

Een **venv** isoleert alleen de Python-libraries. Het is een map met een eigen `python`-link en eigen `site-packages`. Al de rest deelt de app met de server:

- de Python-versie zelf (de venv verwijst naar de Python van de server);
- de systeembibliotheken;
- de bestanden, de gebruikers, de processen en het netwerk.

Twee apps in een venv zien elkaars processen en moeten verschillende poorten gebruiken op hetzelfde IP-adres.

Een **container** isoleert het hele user space-deel van het besturingssysteem. Ze deelt enkel de kernel met de server, en gebruikt daarvoor Linux-technieken:

- **namespaces** geven de container een eigen bestandssysteem (mnt), eigen processen (pid), een eigen netwerk (net) met een eigen IP-adres, en een eigen hostname;
- **cgroups** beperken CPU en geheugen;
- het **union file system** bouwt het image op in lagen.

In de container zitten een eigen Python-versie, eigen libraries en de code. Die combinatie ligt vast in het image.

| | venv | Container |
| --- | --- | --- |
| Wat is geïsoleerd | Python-packages | Bestandssysteem, processen, netwerk, hostname, packages, Python-versie |
| Python-versie | Die van de server | Die van het image (`python:3.12-slim`) |
| Netwerk | Rechtstreeks op het IP van de server | Eigen IP op `docker0`, bereikbaar via port mapping |
| Wat je deployt | Code + `requirements.txt`, server installeert | Een image dat overal hetzelfde draait |
| Opstarten na reboot | Zelf regelen (script, systemd) | `--restart unless-stopped` |

## 2. Welke voordelen biedt Docker voor een reproduceerbare deployment?

- **Zelfde omgeving overal.** Het image bevat de Python-versie, de libraries en de code. Wat op de LABVM werkt, werkt ook op de CML-server ("works on my machine" verdwijnt).
- **De Dockerfile is het recept als code.** Ze staat in GitHub, met versiebeheer.
- **Onveranderlijk (immutable).** Een nieuwe versie is een nieuw image en een nieuwe container. Je past niets aan op een draaiende server. Terugdraaien kan door de vorige image-tag te starten.
- **Minder afhankelijk van de server.** De server heeft alleen Docker nodig, geen Python-pakketten. Problemen zoals `externally-managed-environment` of een andere Python-versie op de server spelen niet.
- **Snel.** Door de laagcache wordt bij een codewijziging alleen de laatste laag opnieuw gebouwd.
- **Eenvoudig vervangen.** `docker rm -f` en `docker run` geven een schone start. Met een volume blijven de data bewaard.

## 3. Welke software moet op de Linux-server geïnstalleerd zijn?

| Software | venv-methode | Docker-methode |
| --- | --- | --- |
| OpenSSH-server | Ja (automatisering vanaf de LABVM) | Ja |
| git | Ja (code ophalen) | Ja (code ophalen om te bouwen) |
| curl | Ja (healthcheck) | Ja (healthcheck) |
| python3 | Ja | Nee (zit in het image) |
| python3-venv, python3-pip | Ja | Nee |
| Flask, cryptography (via pip in de venv) | Ja | Nee (zit in het image) |
| Docker Engine (docker.io of docker-ce) + containerd | Nee | Ja, service enabled en gestart |

Bij beide methoden is netwerktoegang nodig tijdens de deployment, via Dynamic PAT op R1. Dat is voor apt, GitHub, PyPI en Docker Hub.

## 4. Hoe verloopt het netwerkverkeer van een externe client tot de Flask-applicatie in een container?

Voorbeeld: de LABVM opent `http://192.168.132.100:50505`.

1. **Client → R1.** De LABVM stuurt een pakket van 192.168.132.x naar 192.168.132.100:50505. R1 Ethernet0/0 (`ip nat outside`) ontvangt het.
2. **Static PAT op R1.** De regel `ip nat inside source static tcp 10.123.7.254 5050 192.168.132.100 50505` vertaalt het bestemmingsadres naar 10.123.7.254:5050. Het bronadres van de client blijft gelijk.
3. **Routing intern.** R1 stuurt het pakket via Ethernet0/1 (`ip nat inside`) en SW2 naar ubuntu-te ens2.
4. **Serverpoort → containerpoort.** Door `-p 5050:5050` heeft Docker een DNAT-regel in iptables gezet (en een docker-proxy). Die stuurt verkeer op poort 5050 van de server naar het IP van de container op het `docker0`-bridge-netwerk (172.17.0.x), poort 5050.
5. **Flask.** In de container luistert Flask op `0.0.0.0:5050` en antwoordt.
6. **Terugweg.** Het antwoord gaat naar de server en naar R1. R1 vertaalt het bronadres terug naar 192.168.132.100:50505, en de LABVM ontvangt het.

Bij de venv-methode valt stap 4 weg: Flask luistert rechtstreeks op poort 5050 van de server.

Op de pagina zie je bij "Called via IP Gateway" in beide gevallen het IP van de LABVM, want Static PAT en de DNAT van Docker veranderen alleen de bestemming, niet de bron.

Test je op de server zelf met `curl 127.0.0.1:5050`, dan toont de container 172.17.0.1, de gateway van `docker0`. Zo'n lokale verbinding loopt via de docker-proxy, en die maakt zelf een nieuwe verbinding naar de container.

## 5. Welke deploymentmethode is het meest geschikt voor meerdere applicaties op verschillende servers?

**Containers.** Redenen:

- Een image bouw je één keer, zet je in een registry (Docker Hub, GitHub Container Registry) en start je op elke server met Docker. Je hoeft niet op elke server Python en libraries te installeren.
- Elke app heeft haar eigen libraries en Python-versie. Er zijn dus geen conflicten tussen apps op dezelfde server.
- De deployment is overal hetzelfde commando. Dat is eenvoudig te automatiseren met scripts, Ansible of een CI/CD-pipeline (bv. GitHub Actions bij elke push).
- Voor veel apps en servers neem je een orchestrator. **Docker Compose** beschrijft meerdere containers op één host declaratief. **Kubernetes** verdeelt containers over meerdere servers, met schaling, self-healing en rolling updates.

Een venv blijft handig tijdens het ontwikkelen op je eigen machine. Op meerdere servers wordt het snel onbeheersbaar, omdat elke server dan zelf correct moet zijn voorbereid.
