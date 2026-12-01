#!/usr/bin/env bash
# Descarrega a base de dados de vulnerabilidades do Trivy, antes da análise. O registry por omissão
# (mirror.gcr.io) responde por vezes 429 Too Many Requests: tenta outros e repete, com espera crescente.
# Não altera a análise: só separa uma falha de rede de uma vulnerabilidade encontrada.
#
# Uso: trivy-db.sh <pasta ou volume Docker onde fica a cache do Trivy>
set -euo pipefail

CACHE=${1:?Uso: trivy-db.sh <pasta ou volume Docker>}
TRIVY_IMAGE=${TRIVY_IMAGE:-aquasec/trivy:0.76.1}
DB_REPOS=${DB_REPOS:-ghcr.io/aquasecurity/trivy-db:2 public.ecr.aws/aquasecurity/trivy-db:2 mirror.gcr.io/aquasec/trivy-db:2}
ESPERAS=${ESPERAS:-15 30 60}

user=()
case "$CACHE" in
    /*) mkdir -p "$CACHE"; user=(--user "$(id -u):$(id -g)") ;;   # pasta: os ficheiros ficam do utilizador
esac

for espera in $ESPERAS 0; do
    for repo in $DB_REPOS; do
        echo "Base de dados do Trivy: $repo"
        if docker run --rm "${user[@]}" -v "$CACHE:/cache" "$TRIVY_IMAGE" \
            image --cache-dir /cache --download-db-only --no-progress --db-repository "$repo"; then
            echo "✓ base de dados descarregada"
            exit 0
        fi
    done
    [ "$espera" = 0 ] || { echo "Nenhum registry respondeu: nova tentativa em $espera s"; sleep "$espera"; }
done
echo "✗ Não foi possível descarregar a base de dados do Trivy de nenhum registry" >&2
exit 1
