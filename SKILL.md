---
name: chatlog
description: "Query and summarize WeChat chat history from the local chatlog API. Use this skill whenever the user mentions WeChat messages, group chat summaries, chat history, 微信聊天记录, 群聊总结, 聊天总结, 蒸馏群聊, 私聊总结, 私信记录, chatlog, or wants to look up what was discussed in a WeChat group or private conversation. Also trigger when the user names a specific WeChat group or contact and wants to know what they talked about, even if they don't say 'WeChat' explicitly."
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

If the user says "this week" or "recent days" without specifying, check the last 7 days and summarize only days with >10 lines. Skip days with 0-10 lines (noise only).

For very long fetches (>2000 lines total), save to `/tmp/chatlog-<group>-<date>.txt` and read in chunks rather than holding everything in context at once.

### Multi-day aggregation

When summarizing multiple days together, produce **one unified summary** — not one summary per day. Merge topics that span days, and note the date when it matters (e.g., "话题延续自周三"). Exception: if the user explicitly asks for a per-day breakdown, do one summary block per day with a `📅 YYYY-MM-DD` header.

## Analysis Modes

Pick the mode based on what the user asks. If unclear, auto-detect: tech Q&A threads with code/links → Mode 2; private 1-on-1 chat → Mode 3; otherwise → Mode 1.

### Mode 1: 群聊总结

For "总结", "summary", "报告", or when the user just names a group + timeframe.

The goal is to distill hundreds of fragmented chat messages into a scannable digest that captures the substance without the noise. Group related messages into coherent topics by time proximity and content — chat messages arrive in fragments but the underlying discussions are continuous threads.

**Output template:**

```
📊 概况：XX条消息 · HH:MM–HH:MM · N人参与
整体评价：（风格描述 — 活跃/技术向/水群/冷清 + 一句话定性）

1️⃣ 话题名（简短）🔥🔥🔥（1-5个火表示热度）
参与者：去重后最多5人，用显示名不用wxid
时间段：HH:MM–HH:MM
过程：50-200字概述，抓住讨论的实质——是什么问题、谁提出来的、讨论走向如何
结论：一句话总结最终共识或决定（无明确结论则省略此行）
------------

💬 金句 / 精彩瞬间（有亮点时才写，无则省略整块）
- "引用原文，尽量完整" —— 发言人

📌 共识 / 待办（有明确行动项或结论时才写，无则省略整块）
- 具体事项，点名相关人

🏆 最活跃：Name1 · Name2 · Name3（发言最多的3-5人）
```

**Rules:**
- Keep to 5 main topics max. List extra minor topics in one short line at the end: "其他零散话题：A、B、C"
- Skip pure emoji/sticker exchanges when identifying topics — they're reactions, not content
- 概况 message count = total non-system lines in the raw log
- 结论 only appears when a topic reached a real decision or explicit answer — don't force it
- 金句 should be genuinely interesting or funny, not just any sentence — if nothing stands out, omit the block entirely
- 共识/待办 only appears when someone explicitly committed to something, or a clear group decision was made

**Edge cases:**
- **<20 messages** (very sparse): skip the topic structure; write 2-3 sentences of free prose under 整体评价, then stop. Don't inflate thin content with empty template slots.
- **Single topic all day**: use 1️⃣ only, no need to hunt for 5 topics. Accuracy over completeness.
- **Mostly stickers/images**: note it in 整体评价 ("以表情包为主，文字内容较少") and summarize only the text threads.

### Mode 2: 技术讨论分析

For "技术总结", "tech analysis", or when the content is clearly technical Q&A.

Structure the discussion into independent Q&A pairs, preserving chronological order. For each:

- **问题N**：concise problem description with scenario and context
- **回答N**：concrete solution steps, tools, resources
- **补充**：caveats, experience-based insights, related links

Preserve all links and code references. Strip filler phrases. Highlight warnings and practical tips that come from real experience rather than theory.

### Mode 3: 私聊总结

For 1-on-1 conversations ("私信", "私聊", "和XX的对话").

Private chats have a different rhythm than group chats — fewer participants, more continuity, often a single narrative arc. Summarize as a conversation story rather than topic fragments.

**Output template:**

```
💬 对话概况：XX条消息 · HH:MM–HH:MM · 双方
整体基调：（一句话定性 — 轻松/商务/情感支持/解决问题/闲聊等）

📖 对话脉络
（150-300字连贯叙述，描述对话的起点、走向和结尾。不要列表，写成段落。
  重点捕捉：双方态度、情绪变化、是否达成目的。）

📌 关键信息 / 约定（有则写，无则省略）
- 具体事项或约定

💡 值得注意（有特别值得记住的信息或情绪信号则写，无则省略）
- 一句话说明
```

## Stopping

```bash
bash ~/.claude/skills/chatlog/scripts/server.sh stop
```
