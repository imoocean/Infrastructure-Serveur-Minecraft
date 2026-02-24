# 🎮 Infrastructure Serveur Minecraft (Proxmox / Docker / Crafty)

Ce dépôt contient l'infrastructure complète en tant que code (IaC) et la documentation pour déployer un serveur Minecraft professionnel, sécurisé et hautement disponible. 

L'architecture repose sur des conteneurs isolés, un masquage réseau complet via Cloudflare et Playit.gg, et une stratégie de sauvegarde redondante automatisée vers un NAS.

---

## 🏗️ Architecture & Choix Techniques

Notre infrastructure adopte une approche de "Défense en profondeur" (Defense in Depth) pour garantir la sécurité et la continuité du service.

### 1. Hébergement : Proxmox & LXC Non-Privilégié
* **Isolation stricte :** Le serveur tourne dans un conteneur Linux (LXC) non-privilégié sous Proxmox. L'utilisateur "root" du conteneur est vu par l'hôte physique comme l'utilisateur `100000`, ce qui empêche toute compromission du système hôte en cas de faille du serveur Minecraft.
* **Auto-Start :** Le conteneur (LXC) est configuré avec l'option "Start at boot" pour relancer l'environnement automatiquement après un redémarrage de l'hyperviseur.

### 2. Conteneurisation : Docker & Crafty Controller 4
* L'administration du serveur se fait via l'application **Crafty 4**, déployée via `docker-compose.yml`.
* Les sauvegardes locales de Crafty sont mappées hors de Docker vers le répertoire hôte (`/opt/crafty/backups`) pour être captées par nos scripts de sauvegarde réseau.

### 3. Réseau & Sécurité : Cloudflare + Playit.gg
Pour masquer l'adresse IP publique et sécuriser les ports, nous utilisons un tunnel hybride :
* **Cloudflared :** Un conteneur gère un tunnel direct vers Cloudflare pour sécuriser l'accès web.
* **Playit.gg :** Utilisé pour router le trafic de jeu Minecraft (port 5148 dans notre cas) sans ouvrir de ports sur la box.
* **Enregistrement DNS SRV :** Sur Cloudflare (en mode *DNS Only* / nuage gris), un enregistrement SRV redirige de manière transparente le domaine `minecraft.votredomaine.fr` vers le port exotique de Playit.gg, permettant aux joueurs de se connecter sans spécifier de port.

### 4. Sauvegarde & Archivage (Bind Mount + Rsync)
* Un montage réseau (SMB/CIFS) du NAS est fait directement sur l'hôte Proxmox parent. 
* Il est ensuite "projeté" dans le LXC via un *Bind Mount*. L'option `uid=100000,gid=100000,noperm` force les permissions réseau pour l'environnement non-privilégié.
* Un script Bash (`backup_nas.sh`) exécute un Wake-on-LAN pour réveiller le NAS, suivi d'une copie `rsync` des archives.

---

## 🚀 Déploiement

### Prérequis
* Un serveur Proxmox configuré avec Docker dans un LXC.
* Un NAS réseau (ex: Netgear).
* Un domaine géré sur Cloudflare.

### Installation

1. **Cloner le dépôt et préparer les variables**
 ```bash 
   git clone [https://github.com/imoocean/Infrastructure-Serveur-Minecraft.git](https://github.com/imoocean/Infrastructure-Serveur-Minecraft.git) /opt/crafty 
```
```bash 
   cd /opt/crafty
```
```bash 
   cp .env.example .env
```
Remplissez le fichier .env avec votre Token Cloudflare et les identifiants de votre NAS.

2. **Démarrer les services Docker**

 ```bash 
   docker compose up -d
```

3. **Configuration du Modpack (Ex: Cobblemon Academy)**

* Allouez un minimum de **8 Go de RAM** dans Crafty pour supporter les mods lourds.

* Importez le Server Pack (Format ZIP).

* **Fix Java LTS** : Pour forcer la compatibilité de certains mods qui exigent Java 21, définissez l'Override Java dans Crafty : /usr/lib/jvm/java-21-openjdk-amd64/bin/java.

## 🛡️ Résilience et Haute Disponibilité
Ce serveur est conçu avec une approche "Zéro Maintenance" :

* **Niveau Matériel (BIOS)** : Option AC Power Loss configurée sur On. Le serveur redémarre instantanément en cas de coupure de courant.

* **Niveau OS (Proxmox)** : LXC Autostart activé.

* **Niveau Applicatif (Crafty)** : 
   * Auto-Start de l'instance Minecraft au lancement de Crafty.
   * Crash Detection actif pour redémarrer automatiquement le processus Java en cas de plantage du modpack.
   * Limite du nombre de joueurs (max-players) définie dans server.properties pour préserver la RAM.

## 💾 Stratégie de Sauvegardes Automatisées
Les sauvegardes suivent la règle du "Défense en profondeur" :
* Quotidienne (Local) : Crafty crée un ZIP complet du monde tous les jours à ***20h30**
* Hebdomadaire (NAS) : Chaque **Dimanche à 19h10**, une tâche Cron déclenche le script backup_nas.sh. Le NAS est préalablement allumé via un Raspberry Pi à 19h00 (économie d'énergie) et le script assure la redondance rsync sans écraser les permissions grâce aux flags --no-perms --no-owner.



## 🩺 Guide de Dépannage Rapide

* **Erreur "Incompatible mods found" au démarrage de Minecraft** : Vérifiez le chemin de la version Java 21 dans Crafty.

* **Le serveur ne répond pas sur le nom de domaine** : Vérifiez que le proxy Cloudflare (le nuage) est Gris (DNS Only). Le mode proxy classique ne prend pas en charge le protocole TCP de Minecraft. Vérifiez aussi l'état du tunnel Playit.gg via les logs Docker.

* **Erreur "Permission Denied" lors de la sauvegarde NAS** : Sur l'hôte Proxmox, vérifiez que l'UID 100000 est bien propriétaire du dossier avec ls -l /mnt/nas_netgear. Relancez ensuite le conteneur LXC (pct stop/start) car les points de montage Bind ne se rafraîchissent pas à chaud.

* **Consulter les logs de sauvegarde** : Disponibles dans /var/log/backup_minecraft.log à l'intérieur du conteneur.