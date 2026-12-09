#!/bin/bash
# Controle op ubuntu-te (CML-console, login cisco/cisco) voor je begint
ip -br a show ens2                 # 10.123.7.254/24
ip route | grep default            # via 10.123.7.250
ping -c 2 10.123.7.250               # R1 intern
ping -c 2 8.8.8.8                  # internet via PAT
ping -c 2 github.com               # DNS (via 192.168.132.2, DNS-proxy van VMware)
curl -I https://github.com         # HTTPS: apt, git en docker gebruiken dit
cloud-init status                  # "done" = Docker-installatie van het lab is klaar
command -v docker && docker --version
