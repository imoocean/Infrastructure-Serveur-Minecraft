#!/bin/bash
# --- VERSION SIMPLIFIERÉ POUR BIND MOUNT ---

# On garde ton système de log et de WoL
source "$(dirname "$0")/.env"
MOUNT_POINT="/mnt/nas_backup"
SOURCE_DIR="/opt/crafty/backups"
LOG_FILE="/var/log/backup_minecraft.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a $LOG_FILE
}

log "Démarrage de la sauvegarde..."

# 1. On garde le WoL pour reveiller le NAS si besoin
if ! ping -c 1 -W 1 $NAS_IP &> /dev/null; then
    log "R  veil du NAS..."
    etherwake -i eth0 $NAS_MAC
    sleep 60 # On attend un peu
fi

# 2. On verifie juste si le dossier est accessible
if [ -d "$MOUNT_POINT" ]; then
    log "D  but de la copie Rsync..."
    rsync -avh --delete $SOURCE_DIR/ $MOUNT_POINT/
    log "Sauvegarde terminé"
else
    log "ERREUR : Le dossier NAS n'est pas accessible"
    exit 1
fi