#!/bin/bash
# Chatlog server management script
# Usage: server.sh [start|stop|status]

CONFIG_FILE="$HOME/.chatlog/chatlog-skill.json"
ACTION="${1:-status}"

if [ ! -f "$CONFIG_FILE" ]; then
  echo "NOT_CONFIGURED"
  exit 1
fi

CHATLOG_BIN=$(python3 -c "import json; print(json.load(open('$CONFIG_FILE'))['chatlog_bin'])")
DATA_DIR=$(python3 -c "import json; print(json.load(open('$CONFIG_FILE'))['data_dir'])")
DATA_KEY=$(python3 -c "import json; print(json.load(open('$CONFIG_FILE'))['data_key'])")
PORT=$(python3 -c "import json; print(json.load(open('$CONFIG_FILE')).get('port', 5030))")
WORK_DIR=$(python3 -c "import json; print(json.load(open('$CONFIG_FILE')).get('work_dir', '$HOME/.chatlog/workdir'))")

case "$ACTION" in
  status)
    if curl -s --max-time 2 "http://127.0.0.1:$PORT/api/v1/session" > /dev/null 2>&1; then
      echo "RUNNING on port $PORT"
    else
      echo "STOPPED"
    fi
    ;;
  start)
    if curl -s --max-time 2 "http://127.0.0.1:$PORT/api/v1/session" > /dev/null 2>&1; then
      echo "ALREADY_RUNNING on port $PORT"
      exit 0
    fi
    nohup "$CHATLOG_BIN" server \
      -d "$DATA_DIR" \
      -k "$DATA_KEY" \
      -p darwin -v 3 \
      -w "$WORK_DIR" \
      --auto-decrypt \
      > "$HOME/.chatlog/server.log" 2>&1 &
    for i in 1 2 3 4 5; do
      if curl -s --max-time 1 "http://127.0.0.1:$PORT/api/v1/session" > /dev/null 2>&1; then
        echo "STARTED on port $PORT"
        exit 0
      fi
      sleep 1
    done
    echo "FAILED — check ~/.chatlog/server.log"
    exit 1
    ;;
  stop)
    pkill -f "chatlog server" 2>/dev/null
    echo "STOPPED"
    ;;
  *)
    echo "Usage: server.sh [start|stop|status]"
    exit 1
    ;;
esac
