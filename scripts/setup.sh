#!/bin/bash
# Chatlog first-time setup — detect environment and output JSON config
# Usage: setup.sh [--check-only]

CONFIG_FILE="$HOME/.chatlog/chatlog-skill.json"

# Check existing config
if [ "$1" = "--check-only" ]; then
  if [ -f "$CONFIG_FILE" ]; then
    echo "CONFIGURED"
    cat "$CONFIG_FILE"
  else
    echo "NEEDS_SETUP"
  fi
  exit 0
fi

# Detect chatlog binary
CHATLOG_BIN=""
if command -v chatlog > /dev/null 2>&1; then
  CHATLOG_BIN=$(command -v chatlog)
elif [ -x "$HOME/go/bin/chatlog" ]; then
  CHATLOG_BIN="$HOME/go/bin/chatlog"
fi

if [ -z "$CHATLOG_BIN" ]; then
  echo "MISSING_BINARY"
  echo "Install: go install github.com/sjzar/chatlog@latest"
  echo "Or download from: https://github.com/sjzar/chatlog/releases"
  exit 1
fi
echo "BINARY: $CHATLOG_BIN"

# Detect WeChat data directory
WECHAT_BASE="$HOME/Library/Containers/com.tencent.xinWeChat/Data/Library/Application Support/com.tencent.xinWeChat"
if [ -d "$WECHAT_BASE" ]; then
  DATA_DIR=$(find "$WECHAT_BASE" -maxdepth 2 -mindepth 2 -type d 2>/dev/null | head -1)
  if [ -n "$DATA_DIR" ]; then
    echo "DATA_DIR: $DATA_DIR"
  else
    echo "DATA_DIR: NOT_FOUND"
  fi
else
  echo "DATA_DIR: NOT_FOUND"
fi

echo "NEXT: Run '$CHATLOG_BIN key' to get your data key, then provide it to complete setup."
