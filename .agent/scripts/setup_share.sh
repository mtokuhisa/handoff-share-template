#!/bin/bash
# ============================================================
# handoff/share 統合セットアップスクリプト
# ============================================================
# 使い方:
#   bash .agent/scripts/setup_share.sh
#
# 処理:
#   1. NOTION_TOKEN の入力/検出
#   2. Notion MCP 設定（Claude Code / Cursor）
#   3. 環境変数の永続化
#   4. Notion DB 作成（setup_share_dbs.py 呼び出し）
#
# 前提:
#   - .agent/config/project.json が存在すること
#   - Node.js (npx) と Python3 がインストールされていること
# ============================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# --- カラー定義 ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}  handoff/share セットアップ${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# --- 前提チェック ---
if [[ ! -f "$PROJECT_ROOT/.agent/config/project.json" ]]; then
    echo -e "${RED}エラー: .agent/config/project.json が見つかりません${NC}"
    echo "先に project.json を作成してください。"
    exit 1
fi

PROJECT_NAME=$(python3 -c "import json; print(json.load(open('$PROJECT_ROOT/.agent/config/project.json'))['project']['name'])")
echo -e "プロジェクト: ${GREEN}${PROJECT_NAME}${NC}"
echo ""

if ! command -v npx &> /dev/null; then
    echo -e "${RED}エラー: npx が見つかりません。Node.js をインストールしてください${NC}"
    exit 1
fi

if ! command -v python3 &> /dev/null; then
    echo -e "${RED}エラー: python3 が見つかりません${NC}"
    exit 1
fi

# --- 1. NOTION_TOKEN の取得 ---
echo -e "${CYAN}[1/5]${NC} Notion API トークン..."

NOTION_TOKEN="${NOTION_TOKEN:-}"

if [[ -z "$NOTION_TOKEN" ]]; then
    # 環境変数にない場合は入力を求める
    echo -e "  NOTION_TOKEN が環境変数に見つかりません。"
    echo -n "  Notion API トークンを入力してください: "
    read -r NOTION_TOKEN
    if [[ -z "$NOTION_TOKEN" ]]; then
        echo -e "${RED}エラー: トークンが入力されませんでした${NC}"
        exit 1
    fi
else
    echo -e "  ${GREEN}環境変数から検出しました${NC}"
fi

export NOTION_TOKEN

# --- 2. Notion MCP 設定（Claude Code） ---
echo -e "${CYAN}[2/5]${NC} Claude Code MCP 設定..."

CLAUDE_DIR="$PROJECT_ROOT/.claude"
CLAUDE_SETTINGS="$CLAUDE_DIR/settings.json"
mkdir -p "$CLAUDE_DIR"

MCP_CONFIG='{
  "mcpServers": {
    "notion": {
      "command": "npx",
      "args": ["-y", "@notionhq/notion-mcp-server"],
      "env": {
        "NOTION_API_KEY": "${NOTION_TOKEN}"
      }
    }
  }
}'

if [[ -f "$CLAUDE_SETTINGS" ]]; then
    MERGED=$(python3 -c "
import json, sys

with open('$CLAUDE_SETTINGS', 'r') as f:
    existing = json.load(f)

new_mcp = json.loads('''$MCP_CONFIG''')

if 'mcpServers' not in existing:
    existing['mcpServers'] = {}

if 'notion' in existing.get('mcpServers', {}):
    print('SKIP')
    sys.exit(0)

existing['mcpServers'].update(new_mcp['mcpServers'])

with open('$CLAUDE_SETTINGS', 'w') as f:
    json.dump(existing, f, indent=2, ensure_ascii=False)
    f.write('\n')

print('MERGED')
")
    if [[ "$MERGED" == "SKIP" ]]; then
        echo -e "  ${YELLOW}notion設定が既に存在 → スキップ${NC}"
    else
        echo -e "  ${GREEN}$CLAUDE_SETTINGS にマージしました${NC}"
    fi
else
    echo "$MCP_CONFIG" | python3 -c "
import json, sys
data = json.load(sys.stdin)
with open('$CLAUDE_SETTINGS', 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write('\n')
"
    echo -e "  ${GREEN}$CLAUDE_SETTINGS を作成しました${NC}"
fi

# --- 3. Cursor MCP 設定 ---
echo -e "${CYAN}[3/5]${NC} Cursor MCP 設定..."

CURSOR_DIR="$PROJECT_ROOT/.cursor"
CURSOR_MCP="$CURSOR_DIR/mcp.json"
mkdir -p "$CURSOR_DIR"

if [[ -f "$CURSOR_MCP" ]]; then
    MERGED=$(python3 -c "
import json, sys

with open('$CURSOR_MCP', 'r') as f:
    existing = json.load(f)

new_mcp = json.loads('''$MCP_CONFIG''')

if 'mcpServers' not in existing:
    existing['mcpServers'] = {}

if 'notion' in existing.get('mcpServers', {}):
    print('SKIP')
    sys.exit(0)

existing['mcpServers'].update(new_mcp['mcpServers'])

with open('$CURSOR_MCP', 'w') as f:
    json.dump(existing, f, indent=2, ensure_ascii=False)
    f.write('\n')

print('MERGED')
")
    if [[ "$MERGED" == "SKIP" ]]; then
        echo -e "  ${YELLOW}notion設定が既に存在 → スキップ${NC}"
    else
        echo -e "  ${GREEN}$CURSOR_MCP にマージしました${NC}"
    fi
else
    echo "$MCP_CONFIG" | python3 -c "
import json, sys
data = json.load(sys.stdin)
with open('$CURSOR_MCP', 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write('\n')
"
    echo -e "  ${GREEN}$CURSOR_MCP を作成しました${NC}"
fi

# --- 4. 環境変数の永続化 ---
echo -e "${CYAN}[4/5]${NC} 環境変数の永続化..."

SHELL_RC="$HOME/.zshrc"
if [[ "$SHELL" == */bash ]]; then
    SHELL_RC="$HOME/.bashrc"
fi

if grep -q "NOTION_TOKEN" "$SHELL_RC" 2>/dev/null; then
    echo -e "  ${YELLOW}既存のNOTION_TOKEN設定を検出 → スキップ${NC}"
else
    echo "" >> "$SHELL_RC"
    echo "# Notion MCP 用トークン" >> "$SHELL_RC"
    echo "export NOTION_TOKEN=\"$NOTION_TOKEN\"" >> "$SHELL_RC"
    echo -e "  ${GREEN}$SHELL_RC に追加しました${NC}"
fi

# --- 5. Notion DB 作成 ---
echo -e "${CYAN}[5/5]${NC} Notion DB 作成..."
echo ""
echo "  知見共有用のDBを作成するには、Notion上の親ページIDが必要です。"
echo ""
echo -n "  チーム共有用の親ページID（必須）: "
read -r PROJECT_PAGE_ID

if [[ -z "$PROJECT_PAGE_ID" ]]; then
    echo -e "${RED}エラー: 親ページIDが入力されませんでした${NC}"
    exit 1
fi

echo -n "  プライベート用の親ページID（省略可、Enterでスキップ）: "
read -r PRIVATE_PAGE_ID

PRIVATE_OPT=""
if [[ -n "$PRIVATE_PAGE_ID" ]]; then
    PRIVATE_OPT="--private-page $PRIVATE_PAGE_ID"
fi

echo ""
python3 "$SCRIPT_DIR/setup_share_dbs.py" \
    --project-page "$PROJECT_PAGE_ID" \
    $PRIVATE_OPT

# --- .gitignore 確認 ---
GITIGNORE="$PROJECT_ROOT/.gitignore"
if [[ -f "$GITIGNORE" ]]; then
    NEEDS_ADD=0
    if ! grep -q "settings\.local\.json" "$GITIGNORE" 2>/dev/null; then
        echo "" >> "$GITIGNORE"
        echo "# Claude Code ローカル設定（トークン含む可能性）" >> "$GITIGNORE"
        echo ".claude/settings.local.json" >> "$GITIGNORE"
        NEEDS_ADD=1
    fi
    if ! grep -q "notion_db_ids\.json" "$GITIGNORE" 2>/dev/null; then
        echo "" >> "$GITIGNORE"
        echo "# Notion DB IDs（プロジェクト固有）" >> "$GITIGNORE"
        echo "notion_db_ids.json" >> "$GITIGNORE"
        NEEDS_ADD=1
    fi
    if [[ $NEEDS_ADD -eq 1 ]]; then
        echo -e "  ${GREEN}.gitignore に追記しました${NC}"
    fi
fi

# --- 完了 ---
echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}  セットアップ完了！${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "次のステップ:"
echo "  1. ターミナルを再起動するか: source $SHELL_RC"
echo "  2. Claude Code / Cursor を再起動"
echo "  3. /handoff と /share が使えるようになります"
echo ""
