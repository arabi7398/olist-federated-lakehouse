#!/bin/bash
# =============================================================================
# wait-for-it.sh — TCP-based service readiness checker
# Usage: ./wait-for-it.sh host:port [-t timeout] [-- command args]
# =============================================================================

set -e

TIMEOUT=30
HOST=""
PORT=""
COMMAND=""

usage() {
    echo "Usage: $0 host:port [-t timeout] [-- command args]"
    exit 1
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        *:*)
            HOST=$(echo "$1" | cut -d: -f1)
            PORT=$(echo "$1" | cut -d: -f2)
            shift
            ;;
        -t)
            TIMEOUT=$2
            shift 2
            ;;
        --)
            shift
            COMMAND="$@"
            break
            ;;
        *)
            usage
            ;;
    esac
done

if [ -z "$HOST" ] || [ -z "$PORT" ]; then
    usage
fi

echo "⏳ Waiting for $HOST:$PORT (timeout: ${TIMEOUT}s)..."

start_time=$(date +%s)

while ! (echo > /dev/tcp/$HOST/$PORT) 2>/dev/null; do
    current_time=$(date +%s)
    elapsed=$((current_time - start_time))
    if [ $elapsed -ge $TIMEOUT ]; then
        echo "❌ Timeout waiting for $HOST:$PORT after ${TIMEOUT}s"
        exit 1
    fi
    sleep 1
done

echo "✅ $HOST:$PORT is available!"

if [ -n "$COMMAND" ]; then
    exec $COMMAND
fi
