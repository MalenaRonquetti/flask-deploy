#!/bin/bash
# ============================================================
# prep_docker.sh  (op de server): folders, Docker installeren
# indien nodig, service activeren, starten en controleren
# ============================================================
set -e
source "$(dirname "$0")/_common.sh"

# Bij de eerste boot installeert cloud-init nog pakketten: wacht tot apt vrij is
if command -v cloud-init >/dev/null 2>&1; then
    log "Wachten tot cloud-init klaar is..."
    timeout 600 cloud-init status --wait >/dev/null 2>&1 || true
fi

log "1/4 Folders aanmaken"
sudo mkdir -p "$BASE_DIR"
sudo chown "$(id -un):$(id -gn)" "$BASE_DIR"
mkdir -p "$LOG_DIR" "$DB_DIR"

home_link

# De systeemschijf van ubuntu-te is klein (2,9 GB): Docker-opslag op de datadisk /data
if mountpoint -q /data && ! mountpoint -q /var/lib/docker; then
    log "Docker-opslag op /data zetten (bind mounts)"
    sudo systemctl stop docker docker.socket containerd 2>/dev/null || true
    sudo mkdir -p /data/docker /data/containerd /var/lib/docker /var/lib/containerd
    grep -q " /var/lib/docker " /etc/fstab || \
        echo "/data/docker /var/lib/docker none bind,x-systemd.requires-mounts-for=/data 0 0" | sudo tee -a /etc/fstab >/dev/null
    grep -q " /var/lib/containerd " /etc/fstab || \
        echo "/data/containerd /var/lib/containerd none bind,x-systemd.requires-mounts-for=/data 0 0" | sudo tee -a /etc/fstab >/dev/null
    sudo mount /var/lib/docker
    sudo mount /var/lib/containerd
fi
df -h / /data | sed 's/^/    /'

log "2/4 Docker installeren indien nodig"
if command -v docker >/dev/null 2>&1; then
    log "Docker al aanwezig: $(docker --version)"
else
    apt_update
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q docker.io git curl
fi

log "3/4 Docker-service activeren en starten"
sudo systemctl enable docker
sudo systemctl start docker
sudo usermod -aG docker "$(id -un)"     # geldt pas na opnieuw inloggen; scripts gebruiken anders sudo

log "4/4 Controle"
systemctl is-active docker
systemctl is-enabled docker
sudo docker info --format 'Docker {{.ServerVersion}}, data-root {{.DockerRootDir}}, containers: {{.Containers}}'
log "prep_docker klaar"
