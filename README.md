# Telegrammy

Control Claude Code from your phone via Telegram. Run commands, check builds, and manage sessions from anywhere — even the shower.

## What It Does

Telegrammy sets up Telegram as a **Claude Code channel**, letting you send messages from your phone that appear directly in your Claude Code session. Claude responds, and you see the reply on Telegram.

**Multi-bot routing** lets you target specific machines by @mentioning the right bot in a shared Telegram group.

## Quick Start

### 1. Create a Bot

Open Telegram, message [@BotFather](https://t.me/BotFather):
```
/newbot
```
Give it a name and username (e.g., `MyClaudeBot` / `MyClaudeCodeBot`).
Copy the token.

### 2. Install the Plugin

```bash
claude plugin install telegram@claude-plugins-official
```

### 3. Run Setup

```bash
# Clone and run
git clone https://github.com/whoisjaso/telegrammy.git
cd telegrammy
./setup.sh <your-bot-token>
```

This will:
- Save your bot token
- Enable `channelsEnabled` in Claude Code settings (required gate)
- Configure your shell so every `claude` session auto-enables channels
- Lock access to your Telegram user ID only

### 4. Pair Your Phone

```bash
cc  # or: claude
```

DM your bot on Telegram. It will send a pairing code. In Claude Code:
```
/telegram:access pair <code>
```

Done. Message your bot — Claude responds.

## Multi-Bot Setup (Multiple Machines)

Control specific machines by @mentioning bots in a Telegram group.

### Architecture

```
Telegram Group: "My Claude Sessions"
├── @OfficeBot    → Office desktop Claude Code
├── @HomeBot      → Home machine Claude Code
└── @LaptopBot    → Laptop Claude Code

You: "@OfficeBot check the build status"
→ Only Office desktop responds
```

### Setup

1. **Create a bot per machine** via @BotFather
2. **Create a Telegram group**, add all bots
3. **On each machine**, run:
   ```bash
   # Get the group's chat ID
   ./setup.sh --get-group-id

   # Configure with group routing
   ./setup.sh <bot-token> <group-chat-id>
   ```
4. **In the group**, @mention the bot you want:
   ```
   @OfficeBot run the tests
   @HomeBot check git status
   @LaptopBot what's in my downloads folder
   ```

Each bot only responds when directly @mentioned (`requireMention: true`).

## How It Works

### The `channelsEnabled` Gate

Claude Code has a `channelsEnabled` setting that defaults to `false`. Without it, the entire channel notification system is disabled — the `--channels` flag is silently ignored. This is the #1 reason setups fail.

Telegrammy sets this automatically:
```json
// ~/.claude/settings.json
{ "channelsEnabled": true }
```

### Shell Integration

The setup adds a `claude()` wrapper function to your `.bashrc` that auto-injects `--channels`:

```bash
claude() {
    command claude --channels plugin:telegram@claude-plugins-official "$@"
}
```

Every session gets Telegram channels — no extra flags to remember.

### Access Control

Access is locked to your Telegram user ID via allowlist mode. No one else can reach your bot.

```json
// ~/.claude/channels/telegram/access.json
{
  "dmPolicy": "allowlist",
  "allowFrom": ["your-telegram-id"],
  "groups": {
    "-100xxxx": {
      "requireMention": true,
      "allowFrom": ["your-telegram-id"]
    }
  }
}
```

## Files

```
telegrammy/
├── setup.sh           # Main setup script
├── setup-multibot.sh  # Multi-bot group routing setup
├── README.md
└── .gitignore
```

## Configuration Reference

### access.json Options

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `dmPolicy` | `"pairing"` \| `"allowlist"` \| `"disabled"` | `"pairing"` | Who can DM the bot |
| `allowFrom` | `string[]` | `[]` | Telegram user IDs allowed to interact |
| `groups` | `object` | `{}` | Group chat configurations keyed by chat ID |
| `groups[id].requireMention` | `boolean` | `true` | Only respond to @mentions in groups |
| `groups[id].allowFrom` | `string[]` | `[]` | Restrict which group members can trigger (empty = all) |
| `ackReaction` | `string` | - | Emoji reaction when bot picks up a message (e.g., `"eyes"`) |
| `mentionPatterns` | `string[]` | `[]` | Regex patterns that count as mentions |

### Environment Variables

| Variable | Description |
|----------|-------------|
| `TELEGRAM_BOT_TOKEN` | Bot token from @BotFather |
| `TELEGRAM_STATE_DIR` | Override channel config directory (default: `~/.claude/channels/telegram`) |
| `TELEGRAM_ACCESS_MODE` | Set to `"static"` to disable hot-reloading of access.json |

## Troubleshooting

### Bot "types" but never responds
- **Cause**: `channelsEnabled` is not set to `true` in `~/.claude/settings.json`
- **Fix**: Run `./setup.sh` or manually add `"channelsEnabled": true`

### Bot doesn't respond at all
- **Cause**: Session not started with `--channels`
- **Fix**: Use `cc` alias or run `./setup.sh` to install the shell wrapper

### 409 Conflict errors in logs
- **Cause**: Multiple sessions polling the same bot token
- **Fix**: Only one session can poll per bot. Use multi-bot setup for multiple sessions.

### Pairing code not working
- **Cause**: Code expired (1 hour TTL) or wrong code
- **Fix**: Send a new message to the bot to get a fresh code

## Requirements

- [Claude Code](https://claude.ai/claude-code) v2.1.80+
- [Bun](https://bun.sh) runtime
- Telegram account

## License

MIT
