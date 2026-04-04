# chatlog-skill

Claude Code skill for querying and summarizing WeChat chat history via the local [chatlog](https://github.com/sjzar/chatlog) API.

## Install

```bash
git clone https://github.com/NarwhalChen/chatlog-skill ~/.claude/skills/chatlog
```

## Prerequisites

### 1. Install chatlog

The original repo was taken down. Use this fork:

```bash
# Option A: download pre-built binary from the fork
# https://github.com/TheMagicalForest/sjzar-chatlog

# Option B: build from source
git clone https://github.com/TheMagicalForest/sjzar-chatlog.git
cd sjzar-chatlog && go build -o ~/go/bin/chatlog .
```

### 2. WeChat version compatibility

WeChat for Mac **4.1+ changed the encryption method**, which breaks most existing decryption tools. If you're on 4.1+, you need to downgrade first:

- WeChat version archive: https://github.com/zsbai/wechat-versions
- Related issue tracking the 4.1 encryption change: https://github.com/JaveleyQAQ/WeChatOpenDevTools-Python/issues/157

Recommended: stay on **4.0.x** until the decryption tools catch up.

### 3. Get your data key

WeChat encrypts its local database. You need to extract the decryption key from the running WeChat process:

```bash
~/go/bin/chatlog key
```

This opens a TUI that reads the key from WeChat's memory. **WeChat must be running** when you do this. You'll get a hex string like:

```
Data Key: [dd8e082b826e452d...]
```

Save this — you'll need it for configuration.

### 4. Locate your WeChat data directory

On macOS, WeChat stores data at:

```
~/Library/Containers/com.tencent.xinWeChat/Data/Library/Application Support/com.tencent.xinWeChat/<version>/<account-hash>/
```

The setup script auto-detects this. If it can't find it, check that WeChat has been opened at least once.

## First-time setup

Run `/chatlog` in Claude Code. The skill will:

1. Detect the chatlog binary
2. Auto-detect the WeChat data directory
3. Ask you to run `chatlog key` for the decryption key
4. Save config to `~/.chatlog/chatlog-skill.json`
5. Start the server and begin querying

## Usage

```
/chatlog                          # interactive — asks what you want
总结codefox群的聊天记录              # auto-triggers the skill
帮我看看今天群里聊了什么              # also triggers
```

### Modes

- **群聊总结** (default) — topic-based summary with participants, timestamps, heat ratings
- **技术讨论分析** — structured Q&A extraction for technical discussions

## How it works

```
WeChat app (running)
    ↓ chatlog key (extract decryption key from memory)
WeChat local DB (encrypted SQLite)
    ↓ chatlog server --auto-decrypt
HTTP API on localhost:5030
    ↓ curl
Claude Code (this skill)
    ↓ analyze & summarize
Formatted output
```

## Alternative decryption tool

If `chatlog key` doesn't work for your WeChat version, try:

- https://github.com/Thearas/wechat-db-decrypt-macos — standalone decryptor with MCP support

Note: this tool also broke on WeChat 4.1+.

## Troubleshooting

| Problem | Solution |
|---|---|
| `chatlog key` shows empty key | Make sure WeChat is running, try restarting it |
| Decryption fails on 4.1+ | Downgrade WeChat via [wechat-versions](https://github.com/zsbai/wechat-versions) |
| Server starts but no messages | Check data_dir path — it must point to the versioned account subdirectory |
| `command not found: chatlog` | Binary not in PATH, use full path `~/go/bin/chatlog` |
| Garbled/乱码 in messages | Image references may show as encoded strings — this is normal for non-text messages |

## File structure

```
chatlog/
├── SKILL.md              # Skill instructions (loaded by Claude Code)
├── README.md             # This file
└── scripts/
    ├── server.sh          # Start/stop/status the chatlog server
    └── setup.sh           # First-time setup & environment detection
```

## Credits

- [chatlog](https://github.com/sjzar/chatlog) by sjzar (original, now unavailable)
- [TheMagicalForest/sjzar-chatlog](https://github.com/TheMagicalForest/sjzar-chatlog) (active fork)
- [wechat-db-decrypt-macos](https://github.com/Thearas/wechat-db-decrypt-macos) by Thearas
