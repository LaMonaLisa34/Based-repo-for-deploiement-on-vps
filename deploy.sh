
#!/usr/bin/env bash

set -euo pipefail

# Se placer dans le dossier du projet
APP_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$APP_DIR"

# Charger le script en mémoire avant sa mise à jour par Git
main() {
    echo "=== Début du déploiement ==="

    # Vérifier la présence du fichier .env
    if [[ ! -f .env ]]; then
        echo "ERREUR : fichier .env absent." >&2
        exit 1
    fi

    # Vérifier la branche
    if [[ "$(git branch --show-current)" != "main" ]]; then
        echo "ERREUR : le serveur doit utiliser la branche main." >&2
        exit 1
    fi

    # Refuser un dépôt contenant des modifications locales
    if [[ -n "$(git status --porcelain)" ]]; then
        echo "ERREUR : modifications locales détectées." >&2
        git status --short
        exit 1
    fi

    # Mettre à jour le code sans fusion automatique
    echo "=== Mise à jour du dépôt ==="
    git pull --ff-only origin main

    # Construire avant de remplacer les conteneurs
    echo "=== Construction des images ==="
    docker compose build

    # Relancer uniquement les services du projet
    echo "=== Démarrage des services ==="
    docker compose up -d --no-build

    # Recréer Nginx pour prendre en compte default.conf
    docker compose up -d --no-deps --force-recreate nginx

    # Vérifier la disponibilité de l'application
    echo "=== Vérification de l'API ==="

    for ((attempt=1; attempt<=15; attempt++)); do
        if curl --fail --silent --max-time 5 \
            http://127.0.0.1:7700/auth > /dev/null; then

            echo "API opérationnelle."

            # Supprimer les images orphelines
            docker image prune -f

            echo "=== Déploiement réussi ==="
            exit 0
        fi

        echo "Tentative $attempt/15..."
        sleep 2
    done

    echo "ERREUR : l'API ne répond pas." >&2
    docker compose ps
    docker compose logs --tail=50

    exit 1
}

main "$@"
