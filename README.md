# chatlog-skill

Claude Code skill for querying and summarizing WeChat chat history via the local [chatlog](https://github.com/TheMagicalForest/sjzar-chatlog) API.

## Install

```bash
git clone https://github.com/NarwhalChen/chatlog-skill ~/.claude/skills/chatlog
```

## Prerequisites

### 1. Install chatlog

Requires Go installed.

```bash
go install github.com/sjzar/chatlog@latest
```

Binary will be at `~/go/bin/chatlog`. Use the fork: [TheMagicalForest/sjzar-chatlog](https://github.com/TheMagicalForest/sjzar-chatlog).

### 2. WeChat version compatibility

chatlog only works with WeChat for Mac **3.x and below**. Newer versions (4.0+) changed the encryption method and break all existing decryption tools.

If you're on a newer version, you need to downgrade:

1. **Quit WeChat** completely.

2. **Download 3.x** from [wechat-versions](https://github.com/zsbai/wechat-versions).

3. **Install over the existing version** — just drag the .app to /Applications and replace.

4. **Handle the database migration.** This is the tricky part. When WeChat upgrades, it may migrate the database to a new format. Downgrading doesn't automatically revert the database. You have two options:

   **Option A: Keep the old DB (recommended if you have a Time Machine backup)**
   
   Restore the WeChat data directory from a backup taken before the upgrade:
   ```
   ~/Library/Containers/com.tencent.xinWeChat/
   ```

   **Option B: Let WeChat re-sync**
   
   If you don't have a backup:
   - Delete (or rename) the existing data directory:
     ```bash
     mv ~/Library/Containers/com.tencent.xinWeChat \
        ~/Library/Containers/com.tencent.xinWeChat.bak
     ```
   - Launch WeChat 3.8.9 and log in. It will create a fresh database and start syncing messages from the server.
   - WeChat server keeps ~3 days of recent messages. Older messages will only sync when you scroll up in each conversation. Group chats may lose older history entirely.

   **Option C: Extract what you can before downgrading**
   
   If some tools partially work on your current version, decrypt and export whatever you can first, then downgrade for ongoing use.

5. **Prevent auto-updates.** WeChat will try to update itself. Block it:
   ```bash
   # Block WeChat update domain (add to /etc/hosts)
   sudo sh -c 'echo "127.0.0.1 dldir1.qq.com" >> /etc/hosts'
   ```
   Or use Little Snitch / Lulu to block WeChat's update requests.

- Related issue tracking encryption changes: https://github.com/JaveleyQAQ/WeChatOpenDevTools-Python/issues/157

### 3. Run first-time setup

The skill handles data key extraction and data directory detection automatically. Just run `/chatlog` in Claude Code with WeChat 3.8.9 running — it will guide you through the rest.

> **Note:** The data key changes if you log out and back in, or if WeChat re-creates its database. The skill will prompt you to re-run `chatlog key` if decryption stops working.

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

- **群聊总结** (default) — topic digest with stats header, per-topic conclusions, highlights, and action items. Auto-selected for group chats.
- **技术讨论分析** — structured Q&A extraction for technical discussions. Auto-selected when content is primarily code/links/Q&A threads.
- **私聊总结** — narrative prose summary for 1-on-1 conversations. Auto-selected for private chats.

The skill auto-detects the right mode based on context. You can also request one explicitly: "技术分析" or "私聊总结".

## How it works

```
WeChat 3.8.9 (running)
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

If `chatlog key` doesn't work for your setup, try:

- https://github.com/Thearas/wechat-db-decrypt-macos — standalone decryptor with MCP support

Note: this tool also requires WeChat 3.8.9 or below.

## Troubleshooting

| Problem | Solution |
|---|---|
| `chatlog key` shows empty key | Make sure WeChat 3.8.9 is running, try restarting it |
| Decryption fails | Check WeChat version — must be 3.8.9 or below |
| Server starts but no messages | Check data_dir path — must point to the versioned account subdirectory |
| Messages missing after downgrade | WeChat server only keeps ~3 days. Older group history may be lost without backup |
| `command not found: chatlog` | Binary not in PATH, use full path `~/go/bin/chatlog` |
| Key stopped working | Re-run `chatlog key` — the key changes on re-login or DB re-creation |
| WeChat auto-updated | Block `dldir1.qq.com` in /etc/hosts and reinstall 3.8.9 |
| Garbled/乱码 in messages | Image references show as encoded strings — this is normal for non-text messages |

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

- [chatlog](https://github.com/sjzar/chatlog) by sjzar
- [TheMagicalForest/sjzar-chatlog](https://github.com/TheMagicalForest/sjzar-chatlog) (fork)
- [wechat-db-decrypt-macos](https://github.com/Thearas/wechat-db-decrypt-macos) by Thearas
- [wechat-versions](https://github.com/zsbai/wechat-versions) — WeChat version archive
