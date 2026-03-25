#!/usr/bin/env bash
# Telegrammy Multi-Bot Setup — Route messages to specific machines via @mentions
#
# Usage:
#   ./setup-multibot.sh <bot-token> <group-chat-id> [your-telegram-id]
#
# This configures a single machine's bot for group-based routing.
# Run on each machine with that machine's bot token.
#
# Example:
#   # On office desktop (using @OfficeBot):
#   ./setup-multibot.sh "111:AAA..." "-1001234567890" "6579445834"
#
#   # On home machine (using @HomeBot):
#   ./setup-multibot.sh "222:BBB..." "-1001234567890" "6579445834"
#
#   # Then in the Telegram group:
#   @OfficeBot check the build     → routes to office
#   @HomeBot run the tests          → routes to home

set -euo pipefail

CHANNEL_DIR="$HOME/.claude/channels/telegram"

RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
NC='\033[0m'

print_step() { echo -e "${CYAN}[*]${NC} $1"; }
print_ok() { echo -e "${GREEN}[+]${NC} $1"; }
print_err() { echo -e "${RED}[-]${NC} $1"; }

if [[ $# -lt 2 ]]; then
    echo "Telegrammy Multi-Bot Setup"
    echo ""
    echo "Usage: ./setup-multibot.sh <bot-token> <group-chat-id> [your-telegram-id]"
    echo ""
    echo "To find your group chat ID:"
    echo "  1. Add the bot to a Telegram group"
    echo "  2. Send a message in the group"
    echo "  3. Run: ./setup.sh --get-group-id"
    echo ""
    echo "To find your Telegram user ID:"
    echo "  DM @userinfobot on Telegram"
    exit 1
fi

BOT_TOKEN="$1"
GROUP_ID="$2"
USER_ID="${3:-}"

# --- Validate token ---
print_step "Validating bot token..."
BOT_RESPONSE=$(curl -s "https://api.telegram.org/bot${BOT_TOKEN}/getMe")
BOT_OK=$(echo "$BOT_RESPONSE" | python3 -c "import json,sys; print(json.load(sys.stdin).get('ok', False))" 2>/dev/null)

if [[ "$BOT_OK" != "True" ]]; then
    print_err "Invalid bot token."
    exit 1
fi

BOT_NAME=$(echo "$BOT_RESPONSE" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['username'])" 2>/dev/null)
print_ok "Bot: @${BOT_NAME}"

# --- Save token ---
mkdir -p "$CHANNEL_DIR"
echo "TELEGRAM_BOT_TOKEN=${BOT_TOKEN}" > "$CHANNEL_DIR/.env"
print_ok "Token saved"

# --- Build access.json ---
print_step "Configuring group routing..."

if [[ -n "$USER_ID" ]]; then
    ALLOW_FROM="\"${USER_ID}\""
    GROUP_ALLOW="\"${USER_ID}\""
else
    ALLOW_FROM=""
    GROUP_ALLOW=""
fi

cat > "$CHANNEL_DIR/access.json" << JSONEOF
{
  "dmPolicy": "allowlist",
  "allowFrom": [
    ${ALLOW_FROM}
  ],
  "groups": {
    "${GROUP_ID}": {
      "requireMention": true,
      "allowFrom": [${GROUP_ALLOW}]
    }
  },
  "pending": {},
  "ackReaction": "eyes"
}
JSONEOF

print_ok "Group ${GROUP_ID} configured with requireMention: true"

# --- Ensure channelsEnabled ---
SETTINGS_FILE="$HOME/.claude/settings.json"
if [[ -f "$SETTINGS_FILE" ]]; then
    python3 -c "
import json
with open('$SETTINGS_FILE') as f:
    s = json.load(f)
if not s.get('channelsEnabled'):
    s['channelsEnabled'] = True
    with open('$SETTINGS_FILE', 'w') as f:
        json.dump(s, f, indent=2)
    print('Enabled channelsEnabled')
else:
    print('channelsEnabled already set')
" 2>/dev/null
fi

# --- Done ---
echo ""
echo -e "${GREEN}Multi-bot setup complete for @${BOT_NAME}${NC}"
echo ""
echo "This machine will respond to @${BOT_NAME} mentions in group ${GROUP_ID}"
echo ""
echo "Start Claude Code: cc"
echo "In the group: @${BOT_NAME} <your command>"
