---
name: chatlog
description: "Query and summarize WeChat chat history from the local chatlog API. Use this skill whenever the user mentions WeChat messages, group chat summaries, chat history, 微信聊天记录, 群聊总结, 聊天总结, 蒸馏群聊, chatlog, or wants to look up what was discussed in a WeChat group or private conversation. Also trigger when the user names a specific WeChat group or contact and wants to know what they talked about, even if they don't say 'WeChat' explicitly."
user-invocable: true
---

# Chatlog

Retrieve and analyze WeChat chat history via a local HTTP API backed by [chatlog](https://github.com/sjzar/chatlog). The API serves decrypted messages from the local WeChat database — no cloud, no bot, fully offline.

## Setup

Run the setup script to check if everything is configured:

```bash
bash ~/.claude/skills/chatlog/scripts/setup.sh --check-only
```

- **CONFIGURED** — proceed to "Start the server" below.
- **NEEDS_SETUP** — run the full setup flow:

  1. Run `bash ~/.claude/skills/chatlog/scripts/setup.sh` to auto-detect binary and data directory.
  2. Extract the data key. This requires GUI interaction — tell the user:
     > Make sure WeChat 3.8.9 is running, then type: `! <chatlog-bin> key`
     
     The TUI reads the decryption key from WeChat's memory. The user will see a hex string like `dd8e082b...`. If the key is empty, WeChat isn't running or the version is too new.
  3. Once you have binary path, data dir, and data key, write the config:

```bash
mkdir -p ~/.chatlog
cat > ~/.chatlog/chatlog-skill.json << 'EOF'
{
  "chatlog_bin": "<path-to-chatlog>",
  "data_dir": "<wechat-data-dir>",
  "data_key": "<hex-key>",
  "platform": "darwin",
  "version": 3,
  "work_dir": "~/.chatlog/workdir",
  "port": 5030
}
EOF
```

## Start the server

```bash
bash ~/.claude/skills/chatlog/scripts/server.sh start
```

This handles everything: checks if already running, reads config, starts in background, waits for readiness. The port comes from `chatlog-skill.json` (default 5030).

## API

Base: `http://127.0.0.1:<port>` (read port from config, default 5030)

| Endpoint | What it returns |
|---|---|
| `GET /api/v1/session` | Recent conversations — name, ID, last active time |
| `GET /api/v1/chatlog?talker=<ID>&time=YYYY-MM-DD` | Messages for one contact/group on one date |
| `GET /api/v1/chatroom` | All groups (CSV) |
| `GET /api/v1/contact` | All contacts (CSV) |

Use `curl -s` to call these. Save large outputs to `/tmp/` and read in chunks.

### Finding the target

Search sessions by name: `curl -s http://127.0.0.1:<port>/api/v1/session | grep -i '<name>'`

Groups have IDs like `12345@chatroom`. Private contacts have wxid like `wxid_abc123`.

### Message format

```
DisplayName(wxid) HH:MM:SS
message content
```

Special patterns: `"我"` = device owner, `![图片](url)` = image, `![动画表情](url)` = sticker, `[链接|title](url)` = shared link, `> quote` = reply, `"name" 撤回了一条消息` = recalled.

### Fetching multiple days

Each day must be fetched separately. Check which days have content first:

```bash
for d in YYYY-MM-{DD,DD,DD}; do
  count=$(curl -s "http://127.0.0.1:<port>/api/v1/chatlog?talker=<ID>&time=$d" | wc -l)
  [ "$count" -gt 0 ] && echo "$d: $count lines"
done
```

## Analysis Modes

Pick the mode based on what the user asks. Default to **群聊总结** if unclear.

### Mode 1: 群聊总结

For "总结", "summary", "报告", or when the user just names a group + timeframe.

The goal is to distill hundreds of fragmented chat messages into a scannable digest that captures the substance without the noise. Group related messages into coherent topics by time proximity and content — chat messages arrive in fragments but the underlying discussions are continuous threads.

**Output template:**

```
整体评价：（一句话描述风格 — 活跃、冷清、技术向、水群等）

1️⃣ 话题名（简短）🔥🔥🔥（1-5个火表示热度）
参与者：去重后最多5人，用显示名不用wxid
时间段：HH:MM - HH:MM
过程：50-200字概述，抓住讨论的实质和结论
评价：一句话点评
------------
```

Keep to 5 main topics max. List extra minor topics briefly at the end. Close with top 5 most active speakers. Skip pure emoji/sticker messages when identifying topics — they're reactions, not content.

### Mode 2: 技术讨论分析

For "技术总结", "tech analysis", or when the content is clearly technical Q&A.

Structure the discussion into independent Q&A pairs, preserving chronological order. For each:

- **问题N**：concise problem description with scenario and context
- **回答N**：concrete solution steps, tools, resources
- **补充**：caveats, experience-based insights, related links

Preserve all links and code references. Strip filler phrases. Highlight warnings and practical tips that come from real experience rather than theory.

## Stopping

```bash
bash ~/.claude/skills/chatlog/scripts/server.sh stop
```
