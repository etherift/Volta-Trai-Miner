#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
POOL_URL="${POOL_URL:-}"
WALLET="${WALLET:-}"
WORKER="${WORKER:-$(hostname)}"
PASSWORD="${PASSWORD:-}"
GPUS="${GPUS:-}"

if [[ -z "$POOL_URL" || -z "$WALLET" ]]; then
  echo "Usage: POOL_URL=stratum+tls://<POOL_HOST>:<PORT> WALLET=trai1... [WORKER=rig1] [GPUS=0,1] $0 [extra args...]" >&2
  exit 1
fi

ARGS=(
  --pool
  --stratum "$POOL_URL"
  -a "$WALLET"
  -w "$WORKER"
  -p "$PASSWORD"
)
if [[ -n "$GPUS" ]]; then
  ARGS+=(--gpus "$GPUS")
fi

exec "$DIR/tenrai-volta-miner" "${ARGS[@]}" "$@"
