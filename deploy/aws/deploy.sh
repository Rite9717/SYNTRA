#!/usr/bin/env bash
set -euo pipefail

# Run this script from the SYNTRA repository root on the EC2 instance:
#   chmod +x deploy/aws/deploy.sh
#   ./deploy/aws/deploy.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
cd "${REPO_ROOT}"

ENV_FILE="${REPO_ROOT}/.env.prod"
COMPOSE_FILE="${REPO_ROOT}/docker-compose.prod.yml"

if ! command -v docker >/dev/null 2>&1; then
  echo "Error: docker is not installed." >&2
  exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
  echo "Error: docker compose plugin is not installed." >&2
  exit 1
fi

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "Creating ${ENV_FILE} with generated secrets..."
  cp "${SCRIPT_DIR}/env.prod.example" "${ENV_FILE}"

  # Best-effort EC2 public IP detection via IMDSv2
  TOKEN="$(curl -sS -m 2 -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60" || true)"
  PUBLIC_IP=""
  if [[ -n "${TOKEN}" ]]; then
    PUBLIC_IP="$(curl -sS -m 2 -H "X-aws-ec2-metadata-token: ${TOKEN}" "http://169.254.169.254/latest/meta-data/public-ipv4" || true)"
  fi

  DB_PASS="$(openssl rand -hex 16)"
  DB_ROOT_PASS="$(openssl rand -hex 16)"
  JWT_SEC="$(openssl rand -hex 32)"
  GRAFANA_PASS="$(openssl rand -hex 12)"

  sed -i.bak \
    -e "s|CHANGE_ME_STRONG_DB_PASSWORD|${DB_PASS}|g" \
    -e "s|CHANGE_ME_STRONG_ROOT_PASSWORD|${DB_ROOT_PASS}|g" \
    -e "s|CHANGE_ME_AT_LEAST_32_CHARS_RANDOM_SECRET|${JWT_SEC}|g" \
    -e "s|CHANGE_ME_STRONG_GRAFANA_PASSWORD|${GRAFANA_PASS}|g" \
    "${ENV_FILE}"

  if [[ -n "${PUBLIC_IP}" ]]; then
    sed -i.bak -e "s|http://YOUR_EC2_PUBLIC_IP|http://${PUBLIC_IP}|g" "${ENV_FILE}"
  fi
  rm -f "${ENV_FILE}.bak"
  chmod 600 "${ENV_FILE}"

  echo "Generated ${ENV_FILE}."
  echo "Grafana admin password saved in .env.prod (GRAFANA_ADMIN_PASSWORD)."
  if [[ -z "${PUBLIC_IP}" ]]; then
    echo "NOTE: Could not auto-detect public IP. Update PUBLIC_URL in .env.prod before opening in a browser."
  fi
fi

if grep -q "CHANGE_ME\|YOUR_EC2_PUBLIC_IP" "${ENV_FILE}"; then
  echo "Error: ${ENV_FILE} still contains placeholder values. Please edit it first." >&2
  exit 1
fi

echo "Building and starting Syntra production stack..."
docker compose -f "${COMPOSE_FILE}" --env-file "${ENV_FILE}" up -d --build

echo "Current container status:"
docker compose -f "${COMPOSE_FILE}" --env-file "${ENV_FILE}" ps
echo ""
echo "Done. Open $(grep '^PUBLIC_URL=' "${ENV_FILE}" | cut -d= -f2-) in your browser."
