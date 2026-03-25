#!/usr/bin/env bash
# Telegrammy Setup — Configure Telegram as a Claude Code channel
#
# Usage:
#   ./setup.sh <bot-token>           # Initial setup
#   ./setup.sh --status              # Check current configuration
#   ./setup.sh --get-group-id        # Discover group chat IDs from recent updates
#
# What this does:
#   1. Saves your bot token
#   2. Enables channelsEnabled in Claude Code settings (required gate)
#   3. Adds shell wrapper so --channels is always passed
#   4. Creates access.json with your Telegram user ID

set -euo pipefail

CHANNEL_DIR="$HOME/.claude/channels/telegram"
SETTINGS_FILE="$HOME/.claude/settings.json"
BASHRC="$HOME/.bashrc"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

print_step() { echo -e "${CYAN}[*]${NC} $1"; }
print_ok() { echo -e "${GREEN}[+]${NC} $1"; }
print_warn() { echo -e "${YELLOW}[!]${NC} $1"; }
print_err() { echo -e "${RED}[-]${NC} $1"; }

# --- Status check ---
if [[ "${1:-}" == "--status" ]]; then
    echo -e "${CYAN}Telegrammy Status${NC}"
    echo "━━━━━━━━━━━━━━━━━"

    # Token
    if [[ -f "$CHANNEL_DIR/.env" ]]; then
        TOKEN=$(grep TELEGRAM_BOT_TOKEN "$CHANNEL_DIR/.env" 2>/dev/null | cut -d= -f2)
        if [[ -n "$TOKEN" ]]; then
            BOT_INFO=$(curl -s "https://api.telegram.org/bot${TOKEN}/getMe" 2>/dev/null)
            BOT_NAME=$(echo "$BOT_INFO" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['username'])" 2>/dev/null || echo "unknown")
            print_ok "Bot: @${BOT_NAME}"
        else
            print_err "Token: not set"
        fi
    else
        print_err "Token: not configured"
    fi

    # channelsEnabled
    if [[ -f "$SETTINGS_FILE" ]]; then
        CHANNELS=$(python3 -c "import json; print(json.load(open('$SETTINGS_FILE')).get('channelsEnabled', False))" 2>/dev/null)
        if [[ "$CHANNELS" == "True" ]]; then
            print_ok "channelsEnabled: true"
        else
            print_err "channelsEnabled: false (channels won't work!)"
        fi
    else
        print_err "settings.json: not found"
    fi

    # Shell wrapper
    if grep -q 'channels plugin:telegram' "$BASHRC" 2>/dev/null; then
        print_ok "Shell wrapper: installed"
    else
        print_warn "Shell wrapper: not installed (--channels won't auto-apply)"
    fi

    # Access
    if [[ -f "$CHANNEL_DIR/access.json" ]]; then
        POLICY=$(python3 -c "import json; print(json.load(open('$CHANNEL_DIR/access.json')).get('dmPolicy', '?'))" 2>/dev/null)
        ALLOWED=$(python3 -c "import json; print(len(json.load(open('$CHANNEL_DIR/access.json')).get('allowFrom', [])))" 2>/dev/null)
        print_ok "Access: ${POLICY} mode, ${ALLOWED} approved user(s)"
    else
        print_warn "Access: not configured"
    fi

    # Plugin
    if [[ -f "$SETTINGS_FILE" ]]; then
        PLUGIN=$(python3 -c "import json; print(json.load(open('$SETTINGS_FILE')).get('enabledPlugins', {}).get('telegram@claude-plugins-official', False))" 2>/dev/null)
        if [[ "$PLUGIN" == "True" ]]; then
            print_ok "Plugin: enabled"
        else
            print_err "Plugin: not enabled (run: claude plugin install telegram@claude-plugins-official)"
        fi
    fi

    exit 0
fi

# --- Get group chat ID ---
if [[ "${1:-}" == "--get-group-id" ]]; then
    if [[ ! -f "$CHANNEL_DIR/.env" ]]; then
        print_err "No bot token configured. Run setup first: ./setup.sh <token>"
        exit 1
    fi

    TOKEN=$(grep TELEGRAM_BOT_TOKEN "$CHANNEL_DIR/.env" | cut -d= -f2)
    print_step "Fetching recent updates..."
    echo "Make sure you've sent a message in the group after adding the bot."
    echo ""

    RESPONSE=$(curl -s "https://api.telegram.org/bot${TOKEN}/getUpdates?limit=20")

    python3 -c "
import json, sys
data = json.loads('''${RESPONSE}''')
if not data.get('ok'):
    print('Error:', data.get('description', 'Unknown'))
    sys.exit(1)
seen = set()
for update in data.get('result', []):
    for key in ['message', 'my_chat_member']:
        obj = update.get(key)
        if obj and 'chat' in obj:
            chat = obj['chat']
            if chat.get('type') in ('group', 'supergroup'):
                cid = chat['id']
                if cid not in seen:
                    seen.add(cid)
                    print(f'  Group: {chat.get(\"title\", \"Unknown\")}')
                    print(f'  Chat ID: {cid}')
                    print(f'  Use: ./setup-multibot.sh <token> {cid}')
                    print()
if not seen:
    print('No groups found. Steps:')
    print('1. Add the bot to a Telegram group')
    print('2. Send any message in that group')
    print('3. Run this command again')
" 2>/dev/null || print_err "Failed to parse response"
    exit 0
fi

# --- Validate args ---
if [[ $# -lt 1 ]]; then
    echo "Telegrammy — Telegram channel for Claude Code"
    echo ""
    echo "Usage:"
    echo "  ./setup.sh <bot-token>       Initial setup"
    echo "  ./setup.sh --status          Check configuration"
    echo "  ./setup.sh --get-group-id    Find group chat IDs"
    echo ""
    echo "Get a bot token from @BotFather on Telegram (/newbot)"
    exit 1
fi

BOT_TOKEN="$1"

# --- Validate token ---
print_step "Validating bot token..."
BOT_RESPONSE=$(curl -s "https://api.telegram.org/bot${BOT_TOKEN}/getMe")
BOT_OK=$(echo "$BOT_RESPONSE" | python3 -c "import json,sys; print(json.load(sys.stdin).get('ok', False))" 2>/dev/null)

if [[ "$BOT_OK" != "True" ]]; then
    print_err "Invalid bot token. Get one from @BotFather on Telegram."
    exit 1
fi

BOT_NAME=$(echo "$BOT_RESPONSE" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['username'])" 2>/dev/null)
print_ok "Bot validated: @${BOT_NAME}"

# --- Save token ---
print_step "Saving bot token..."
mkdir -p "$CHANNEL_DIR"
echo "TELEGRAM_BOT_TOKEN=${BOT_TOKEN}" > "$CHANNEL_DIR/.env"
print_ok "Token saved to ${CHANNEL_DIR}/.env"

# --- Enable channelsEnabled ---
print_step "Enabling channelsEnabled in settings.json..."
if [[ -f "$SETTINGS_FILE" ]]; then
    python3 -c "
import json
with open('$SETTINGS_FILE') as f:
    s = json.load(f)
s['channelsEnabled'] = True

# Also add telegram tool permissions
perms = s.setdefault('permissions', {}).setdefault('allow', [])
for p in ['mcp__telegram__*', 'mcp__plugin_telegram_telegram__*']:
    if p not in perms:
        perms.append(p)

with open('$SETTINGS_FILE', 'w') as f:
    json.dump(s, f, indent=2)
print('done')
" 2>/dev/null
    print_ok "channelsEnabled: true"
else
    print_warn "settings.json not found — creating minimal config"
    mkdir -p "$(dirname "$SETTINGS_FILE")"
    echo '{"channelsEnabled": true, "permissions": {"allow": ["mcp__telegram__*", "mcp__plugin_telegram_telegram__*"]}}' | python3 -m json.tool > "$SETTINGS_FILE"
    print_ok "Created settings.json with channelsEnabled: true"
fi

# --- Shell wrapper ---
print_step "Installing shell wrapper..."
WRAPPER_MARKER="# Telegrammy: auto-enable Telegram channel"

if grep -q "$WRAPPER_MARKER" "$BASHRC" 2>/dev/null; then
    print_ok "Shell wrapper already installed"
else
    cat >> "$BASHRC" << 'BASHEOF'

# Telegrammy: auto-enable Telegram channel
claude() {
    command claude --channels plugin:telegram@claude-plugins-official "$@"
}
alias cc='claude --dangerously-skip-permissions'
alias cc-notg='command claude --dangerously-skip-permissions'
BASHEOF
    print_ok "Shell wrapper added to ${BASHRC}"
fi

# --- Create access.json ---
print_step "Configuring access control..."
if [[ -f "$CHANNEL_DIR/access.json" ]]; then
    print_ok "access.json already exists (keeping current config)"
else
    cat > "$CHANNEL_DIR/access.json" << 'JSONEOF'
{
  "dmPolicy": "pairing",
  "allowFrom": [],
  "groups": {},
  "pending": {},
  "ackReaction": "eyes"
}
JSONEOF
    print_ok "Created access.json (pairing mode — DM the bot to pair)"
fi

# --- Done ---
echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}  Telegrammy setup complete!${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "Next steps:"
echo "  1. Install the plugin (if not already):"
echo "     claude plugin install telegram@claude-plugins-official"
echo ""
echo "  2. Open a NEW terminal and start Claude Code:"
echo "     cc"
echo ""
echo "  3. DM @${BOT_NAME} on Telegram"
echo "     It will send a pairing code."
echo ""
echo "  4. In Claude Code, approve yourself:"
echo "     /telegram:access pair <code>"
echo ""
echo "  For multi-bot setup, see: ./setup-multibot.sh"
