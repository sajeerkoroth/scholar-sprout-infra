#!/usr/bin/env bash
# Runs ON THE VPS as the deploy user, called by the deploy workflow over SSH:
#   deploy.sh <api-tag> <web-tag>
# Pulls the images (before changing .env), restarts, checks health, and rolls back to the previous tags if the API is unhealthy.
set -euo pipefail
cd /opt/scholarsprout

api_tag="${1:?api tag}"
web_tag="${2:?web tag}"
compose=(docker compose -f compose.prod.yml --env-file .env)

prev_api=$(grep '^API_TAG=' .env | cut -d= -f2)
prev_web=$(grep '^WEB_TAG=' .env | cut -d= -f2)
api_port=$(grep '^API_PORT=' .env | cut -d= -f2 || true);api_port=${api_port:-8081}
ghcr_owner=$(grep '^GHCR_OWNER=' .env | cut -d= -f2 || true)
: "${ghcr_owner:?GHCR_OWNER missing from .env}"

set_tags() {
  sed -i "s/^API_TAG=.*/API_TAG=$1/; s/^WEB_TAG=.*/WEB_TAG=$2/" .env
}

healthy() {
  for _ in $(seq 1 30); do
    if curl -fsS "http://127.0.0.1:${api_port}/actuator/health" | grep -q '"status":"UP"'; then
      return 0
    fi
    sleep 4
  done
  return 1
}

echo "Deploying api=${api_tag} web=${web_tag} (was api=${prev_api} web=${prev_web})"
# Pull both images before touching .env: a bad tag must fail here, leaving .env (the rollback target) intact.
docker pull "ghcr.io/${ghcr_owner}/scholarsprout-api:${api_tag}"
docker pull "ghcr.io/${ghcr_owner}/scholarsprout-web:${web_tag}"
set_tags "$api_tag" "$web_tag"
"${compose[@]}" up -d

if healthy; then
  echo "Deploy OK"
  docker image prune -f > /dev/null
else
  echo "API unhealthy: rolling back to api=${prev_api} web=${prev_web}" >&2
  "${compose[@]}" logs --tail=80 api >&2 || true
  set_tags "$prev_api" "$prev_web"
  "${compose[@]}" up -d
  exit 1
fi
