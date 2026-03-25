#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ROOT_DIR}/.env"
EXAMPLE_FILE="${ROOT_DIR}/examples/openclaw.telegram.codex-cli.json"

if [[ ! -f "${ENV_FILE}" ]]; then
  echo ".env not found: ${ENV_FILE}"
  echo "Copy .env.example to .env and fill it first."
  exit 1
fi

# shellcheck disable=SC1090
source "${ENV_FILE}"

: "${TELEGRAM_BOT_TOKEN:?missing TELEGRAM_BOT_TOKEN}"
: "${TELEGRAM_CODEX_BOT_TOKEN:?missing TELEGRAM_CODEX_BOT_TOKEN}"
: "${CODEX_BIN:?missing CODEX_BIN}"
: "${OPENCLAW_CONFIG_PATH:?missing OPENCLAW_CONFIG_PATH}"
: "${OPENCLAW_SERVICE_NAME:?missing OPENCLAW_SERVICE_NAME}"

TMP_FILE="$(mktemp)"
trap 'rm -f "${TMP_FILE}"' EXIT

python3 - "${EXAMPLE_FILE}" "${TMP_FILE}" <<'PY'
import json
import os
import sys

src = sys.argv[1]
dst = sys.argv[2]

with open(src, "r", encoding="utf-8") as f:
    data = json.load(f)

data["agents"]["defaults"]["cliBackends"]["codex-cli"]["command"] = os.environ["CODEX_BIN"]
data["channels"]["telegram"]["botToken"] = os.environ["TELEGRAM_BOT_TOKEN"]
data["channels"]["telegram"]["accounts"]["codex-bot"]["botToken"] = os.environ["TELEGRAM_CODEX_BOT_TOKEN"]

with open(dst, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
    f.write("\n")
PY

install -m 600 "${TMP_FILE}" "${OPENCLAW_CONFIG_PATH}"
systemctl --user restart "${OPENCLAW_SERVICE_NAME}"

echo "Installed config to ${OPENCLAW_CONFIG_PATH}"
echo "Restarted ${OPENCLAW_SERVICE_NAME}"
