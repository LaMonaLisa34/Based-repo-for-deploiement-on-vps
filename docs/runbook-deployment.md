# Runbook — Déploiement manuel de l'API Maison Lefèvre

**Auteur :** Mona Van Willigen  
**Date :** 16 décembre 2026  
**Projet :** Pixelforge — Déploiement, automatisation et sécurisation d'une API

## 1. Objectif

Ce document décrit la procédure de déploiement manuel d'une application REST sur un VPS préalablement sécurisé.

L'objectif est de disposer d'une application fonctionnelle, accessible depuis l'extérieur à travers un reverse proxy Nginx, tout en limitant l'exposition des services internes.

Cette procédure servira de base à l'automatisation du déploiement avec GitHub Actions.

## 2. Environnement technique

| Élément | Configuration |
|---|---|
| Machine virtuelle | vm-09 |
| Système d'exploitation | Ubuntu 24.04.5 LTS |
| Virtualisation | KVM/QEMU |
| Utilisateur | ubuntu |
| Adresse IP publique | 141.95.126.70 |
| Adresse IP privée | 10.10.10.109 |
| Port SSH public | 2209 |
| Port HTTP public | 8109 |
| Mémoire vive | 1,9 Gio |
| Docker | 29.10.2 |
| Docker Compose | v5.8.1 |
| Git | 2.43.0 |
| Reverse proxy | Nginx |
| Base de données | PostgreSQL 16 Alpine |
| Application | Node.js |
| Authentification | JWT |
| Dépôt | LaMonaLisa34/Based-repo-for-deploiement-on-vps |
| Branche de déploiement manuel | main |

## 3. Architecture du déploiement

```text
Internet
    |
    | HTTP : 141.95.126.70:8109
    |
Infrastructure NAT Simplon
    |
    | 10.10.10.109:80
    |
Nginx hôte
    |
    | 127.0.0.1:7700
    |
+--------------------------------------+
| Docker Compose                       |
|                                      |
| Nginx conteneur                      |
|       |                              |
| API Node.js : 3000                   |
|       |                              |
| PostgreSQL : 5432 <---- Adminer      |
|       |                 127.0.0.1    |
| Volume pgdata           :8080        |
+--------------------------------------+
```

Le reverse proxy de l'hôte constitue le point d'entrée HTTP de l'application.

L'API et PostgreSQL ne disposent pas de ports directement publiés sur les interfaces réseau de l'hôte.

Adminer et le Nginx du conteneur sont accessibles uniquement depuis l'interface locale du serveur.

## 4. Préparation du serveur

### 4.1. Connexion SSH

La connexion utilise la clé SSH et l'alias configurés lors de la sécurisation du VPS.

```bash
ssh simplon-vm09
```

### 4.2. Vérification des prérequis

```bash
docker --version
docker compose version
nginx -v
git --version
```

Git était déjà installé. Docker, Docker Compose et Nginx étaient absents du serveur.

### 4.3. Installation de Docker

L'installation est réalisée à partir du dépôt officiel Docker.

Installation des dépendances :

```bash
sudo apt install -y ca-certificates curl
```

Ajout de la clé de signature :

```bash
sudo install -m 0755 -d /etc/apt/keyrings

sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc

sudo chmod a+r /etc/apt/keyrings/docker.asc
```

Ajout du dépôt :

```bash
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update
```

Installation des composants :

```bash
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

### 4.4. Exécution de Docker sans sudo

```bash
sudo usermod -aG docker ubuntu
exit
```

Reconnexion :

```bash
ssh simplon-vm09
```

L'utilisateur peut désormais exécuter les commandes Docker sans utiliser sudo.

**Point de vigilance :** l'appartenance au groupe docker confère des privilèges équivalents à ceux de root. L'accès à ce groupe doit être limité aux utilisateurs autorisés.

### 4.5. Vérification des ressources

```bash
docker --version
docker compose version
free -h
```

Résultats :

| Ressource | Valeur |
|---|---|
| Docker | 29.10.2 |
| Docker Compose | v5.8.1 |
| Mémoire totale | 1,9 Gio |
| Mémoire disponible | 1,5 Gio |
| Swap | 0 octet |

La mémoire disponible s'est révélée suffisante pour construire et démarrer l'application. Aucun espace de swap supplémentaire n'a été configuré.

### 4.6. Installation de Nginx

```bash
sudo apt install nginx -y
nginx -v
sudo systemctl status nginx --no-pager
```

Le service Nginx est démarré.

La page d'accueil par défaut est accessible à l'adresse :

http://141.95.126.70:8109

Ce test valide l'accessibilité HTTP du serveur depuis l'extérieur.

## 5. Récupération du code source

Le dépôt fourni a préalablement été forké sur GitHub.

Sur le VPS :

```bash
mkdir -p ~/apps
cd ~/apps

git clone https://github.com/LaMonaLisa34/Based-repo-for-deploiement-on-vps.git

cd Based-repo-for-deploiement-on-vps
```

Vérification des fichiers de configuration :

```bash
cat .env.example
cat docker-compose.yml
```

Le serveur utilise la branche main. La branche develop est utilisée sur le poste de travail pour préparer les livrables.

## 6. Configuration sécurisée des variables d'environnement

### 6.1. Création du fichier

```bash
cp .env.example .env
chmod 600 .env
```

### 6.2. Génération des secrets

Les valeurs d'exemple sont remplacées par des secrets générés aléatoirement avec OpenSSL.

```bash
cat > .env <<EOF
DB_PASSWORD=$(openssl rand -hex 32)
JWT_SECRET=$(openssl rand -hex 32)
SEED_ADMIN_PASSWORD=$(openssl rand -hex 24)
SEED_USER_PASSWORD=$(openssl rand -hex 24)
EOF
```

| Variable | Utilisation |
|---|---|
| DB_PASSWORD | Authentification PostgreSQL |
| JWT_SECRET | Signature des jetons JWT |
| SEED_ADMIN_PASSWORD | Mot de passe du compte administrateur |
| SEED_USER_PASSWORD | Mot de passe du compte utilisateur |

Les valeurs réelles ne sont pas reproduites dans ce document.

### 6.3. Vérification de la protection

```bash
ls -l .env
git check-ignore .env
git status
```

Résultats constatés :

```text
-rw------- 1 ubuntu ubuntu 290 Dec 16 09:25 .env
.env

On branch main
Your branch is up to date with 'origin/main'.

nothing to commit, working tree clean
```

Le fichier est accessible en lecture et en écriture uniquement par son propriétaire et est exclu du versionnement Git.

## 7. Déploiement des conteneurs

### 7.1. Construction et démarrage

```bash
docker compose up -d --build
```

Le téléchargement des images, la construction de l'application et le démarrage des services se sont déroulés sans erreur.

Temps de construction de l'image API : 16,1 secondes.

### 7.2. Vérification des services

```bash
docker compose ps
```

| Service | État | Port |
|---|---|---|
| db | Healthy | 5432 interne |
| api | Up | 3000 interne |
| nginx | Up | 127.0.0.1:7700 |
| adminer | Up | 127.0.0.1:8080 |

Le réseau Docker Compose et le volume persistant pgdata ont également été créés.

### 7.3. Vérification des journaux

```bash
docker compose logs api
```

Résultat :

```text
Seed : utilisateur admin@example.com créé
Seed : utilisateur user@example.com créé
Seed terminé
Connecté à PostgreSQL (migrations à jour)
API démarrée sur http://localhost:3000
```

Les migrations sont à jour, les comptes de test sont créés et l'application est démarrée.

## 8. Tests internes de l'application

Les premières vérifications sont réalisées directement depuis le VPS avec curl.

### 8.1. Vérification du health check

```bash
curl -i http://127.0.0.1:7700/auth
```

Résultat :

```text
HTTP/1.1 200 OK
```

```json
{"message":"Health check successful"}
```

### 8.2. Consultation des catégories

```bash
curl -s http://127.0.0.1:7700/categories
```

Quatre catégories sont retournées :

- Histoire
- Informatique
- Roman
- Science-fiction

Ce résultat confirme le fonctionnement de la route et de la communication avec PostgreSQL.

### 8.3. Consultation des livres sans authentification

```bash
curl -i http://127.0.0.1:7700/books
```

Résultat :

```text
HTTP/1.1 401 Unauthorized
```

```json
{"message":"Authentification requise"}
```

L'accès anonyme à cette ressource protégée est correctement refusé.

## 9. Configuration du reverse proxy Nginx

### 9.1. Sauvegarde de la configuration initiale

```bash
sudo cp /etc/nginx/sites-available/default \
  /etc/nginx/sites-available/default.bak
```

### 9.2. Modification de la configuration

```bash
sudo nano /etc/nginx/sites-available/default
```

Configuration :

```nginx
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    server_name _;

    location / {
        proxy_pass http://127.0.0.1:7700;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

### 9.3. Validation et rechargement

```bash
sudo nginx -t && sudo systemctl reload nginx
```

### 9.4. Vérification depuis l'extérieur

La route suivante est consultée depuis le navigateur du poste de travail :

http://141.95.126.70:8109/categories

Les quatre catégories sont correctement retournées au format JSON.

Le reverse proxy HTTP est opérationnel.

**Limitation :** contrairement au prérequis indiqué dans le guide, aucun certificat SSL ni accès HTTPS n'était initialement configuré sur le VPS. L'accès public fourni repose sur une redirection HTTP. La configuration HTTPS reste à clarifier avec le formateur.

## 10. Accès sécurisé à Adminer

Adminer n'est pas directement exposé sur Internet.

Un tunnel SSH est établi depuis le poste de travail :

```bash
ssh -N \
  -L 7700:127.0.0.1:7700 \
  -L 8080:127.0.0.1:8080 \
  simplon-vm09
```

L'interface Adminer est ensuite accessible depuis :

http://localhost:8080

Paramètres de connexion :

| Champ | Valeur |
|---|---|
| Système | PostgreSQL |
| Serveur | db |
| Utilisateur | postgres |
| Mot de passe | Variable DB_PASSWORD |
| Base de données | app |

Les quatre tables attendues sont présentes :

- books
- categories
- migrations
- users

**Preuve :** capture d'écran de l'interface Adminer présentant les quatre tables.

![Vérification des tables PostgreSQL dans Adminer](adminer-tables.png)

Le tunnel SSH permet d'accéder au service d'administration sans publier son port sur Internet.

## 11. Vérification de l'authentification JWT

Les tests manuels sont réalisés avec curl et jq plutôt qu'avec Postman, afin de limiter les dépendances logicielles et de conserver les identifiants dans l'environnement du serveur.

Les requêtes authentifiées sont exécutées directement depuis le VPS sur l'interface locale, afin d'éviter la transmission de secrets sur l'accès HTTP public.

### 11.1. Chargement des variables

```bash
source .env
```

### 11.2. Authentification

```bash
curl -i -X POST http://127.0.0.1:7700/auth/login \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"user@example.com\",\"password\":\"$SEED_USER_PASSWORD\"}"
```

L'API retourne un jeton JWT ainsi que les informations du compte utilisateur.

Le compte possède le rôle utilisateur simple : isAdmin vaut false.

Le jeton réel n'est pas reproduit dans ce document.

### 11.3. Récupération du jeton

Vérification de la disponibilité de jq :

```bash
sudo apt install -y jq
```

Le paquet était déjà installé.

```bash
TOKEN=$(curl -s -X POST http://127.0.0.1:7700/auth/login \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"user@example.com\",\"password\":\"$SEED_USER_PASSWORD\"}" \
  | jq -er '.token')
```

### 11.4. Consultation authentifiée des livres

```bash
curl -i http://127.0.0.1:7700/books \
  -H "Authorization: Bearer $TOKEN"
```

Résultat :

```text
HTTP/1.1 200 OK
```

Sept livres sont retournés, accompagnés des informations de leurs catégories respectives.

### 11.5. Vérification du rejet d'un jeton invalide

```bash
curl -i http://127.0.0.1:7700/books \
  -H "Authorization: Bearer invalid-token"
```

Résultat :

```text
HTTP/1.1 401 Unauthorized
```

```json
{"message":"Jeton invalide ou expiré"}
```

### 11.6. Nettoyage recommandé des variables sensibles

```bash
unset TOKEN DB_PASSWORD JWT_SECRET SEED_ADMIN_PASSWORD SEED_USER_PASSWORD
```

## 12. Synthèse des tests

| Test | Résultat attendu | Résultat obtenu | Statut |
|---|---|---|---|
| Démarrage PostgreSQL | Healthy | Healthy | Conforme |
| Démarrage API | Up | Up | Conforme |
| Migrations | À jour | À jour | Conforme |
| Seed | Comptes créés | Comptes créés | Conforme |
| GET /auth | HTTP 200 | HTTP 200 | Conforme |
| GET /categories | HTTP 200 | 4 catégories | Conforme |
| GET /books sans JWT | HTTP 401 | HTTP 401 | Conforme |
| POST /auth/login | Obtention JWT | JWT obtenu | Conforme |
| GET /books avec JWT valide | HTTP 200 | 7 livres | Conforme |
| GET /books avec JWT invalide | HTTP 401 | HTTP 401 | Conforme |
| Reverse proxy HTTP | API accessible | API accessible | Conforme |
| Adminer par tunnel SSH | Tables accessibles | 4 tables | Conforme |
| Accès HTTPS | Connexion chiffrée | Non configuré | À traiter |

Ces vérifications constituent des tests fonctionnels et des premiers contrôles de sécurité. Elles ne constituent pas encore une campagne complète de tests de sécurité.

## 13. Questions de compréhension

### 13.1. Pourquoi publier le port 7700 sur 127.0.0.1 et non sur 0.0.0.0 ?

L'adresse 127.0.0.1 correspond à l'interface de boucle locale. Le port publié est donc destiné à être accessible uniquement depuis le serveur.

Cette configuration oblige les accès externes à passer par le reverse proxy de l'hôte.

Une publication sur 0.0.0.0 rendrait le port accessible sur toutes les interfaces IPv4 du serveur, sous réserve des règles réseau et du pare-feu. Elle pourrait permettre de contourner le reverse proxy.

### 13.2. Où sont stockées les données PostgreSQL ? Que se passe-t-il avec docker compose down -v ?

Les données sont stockées dans le volume Docker nommé pgdata, monté sur le chemin /var/lib/postgresql/data du conteneur PostgreSQL.

Le volume créé porte le nom :

```text
based-repo-for-deploiement-on-vps_pgdata
```

La commande docker compose down arrête et supprime les conteneurs sans supprimer ce volume.

L'option -v entraîne également la suppression du volume et donc la perte des données PostgreSQL qu'il contient.

Cette commande ne doit pas être utilisée lors d'un déploiement standard.

### 13.3. Que se passe-t-il au redémarrage de l'API ?

Le seed est décrit comme idempotent dans le guide. Il vérifie l'existence des données avant leur création afin d'éviter les doublons.

Un redémarrage de l'API ne devrait donc pas recréer les utilisateurs existants.

Ce comportement reste à vérifier expérimentalement par un redémarrage du conteneur et une consultation des journaux.

### 13.4. Pourquoi préférer les migrations à synchronize: true en production ?

Les migrations permettent de versionner et de contrôler les modifications apportées au schéma de la base de données.

Elles rendent les évolutions du schéma reproductibles entre les différents environnements.

À l'inverse, la synchronisation automatique peut modifier directement le schéma au démarrage de l'application et provoquer des changements imprévus, voire des pertes de données.

### 13.5. Pourquoi le fichier .env n'est-il pas dans Git ? Comment l'application reçoit-elle ses valeurs ?

Le fichier .env contient des informations sensibles, notamment les mots de passe et la clé de signature des jetons JWT.

Son exclusion du dépôt évite leur publication dans le code source et dans l'historique Git.

Docker Compose lit le fichier .env et utilise ses valeurs pour remplacer les variables déclarées dans docker-compose.yml.

Les valeurs nécessaires sont ensuite transmises aux conteneurs par les variables d'environnement définies dans la section environment.

Le fichier .env.example reste versionné afin de documenter les variables nécessaires sans divulguer leurs valeurs réelles.

## 14. Mesures de sécurité appliquées

- Connexion SSH par clé.
- Désactivation de l'authentification SSH par mot de passe.
- Protection SSH avec Fail2ban.
- Génération aléatoire des secrets avec OpenSSL.
- Permissions restrictives du fichier .env.
- Exclusion des secrets du dépôt Git.
- Absence de publication directe des ports de PostgreSQL et de l'API.
- Accès à Adminer par tunnel SSH.
- Publication locale du reverse proxy Docker.
- Contrôle d'accès aux ressources protégées par JWT.
- Réalisation des tests authentifiés sur l'interface locale du VPS.

## 15. Conclusion et points restants

Le déploiement manuel de l'application est opérationnel.

Les quatre conteneurs sont démarrés, la base de données est accessible, les migrations sont à jour et les premiers tests d'authentification sont concluants.

L'application est accessible depuis l'extérieur à travers le reverse proxy HTTP Nginx.

Les points suivants restent à traiter :

- Configuration HTTPS selon les possibilités de l'infrastructure fournie.
- Vérification expérimentale de l'idempotence du seed.
- Test préalable sur le poste de développement, non documenté à ce stade.
- Automatisation du déploiement avec Bash et GitHub Actions.
- Automatisation des tests de sécurité et blocage du déploiement en cas d'échec.
