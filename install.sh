#!/bin/bash
# ============================================================
# handoff/share テンプレート インストーラー
# ============================================================
# 使い方:
#   bash <(curl -sL https://raw.githubusercontent.com/mtokuhisa/handoff-share-template/main/install.sh)
#
# または:
#   git clone https://github.com/mtokuhisa/handoff-share-template.git /tmp/_hst
#   bash /tmp/_hst/install.sh
#
# 動作:
#   カレントディレクトリにテンプレートファイルをコピー（既存ファイルは上書きしない）
#   コピー後、AIに /setup-share と言えばセットアップ完了
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

REPO_URL="https://github.com/mtokuhisa/handoff-share-template.git"
TEMP_DIR=$(mktemp -d)

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}  handoff/share テンプレート インストール${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# --- クローン ---
echo -e "${CYAN}[1/3]${NC} テンプレートを取得中..."
git clone --quiet --depth 1 "$REPO_URL" "$TEMP_DIR/repo"
echo -e "  ${GREEN}取得完了${NC}"

# --- コピー（既存ファイルは上書きしない）---
echo -e "${CYAN}[2/3]${NC} ファイルをコピー中..."

COPIED=0
SKIPPED=0

copy_if_missing() {
    local src="$1"
    local dst="$2"
    local dir=$(dirname "$dst")
    mkdir -p "$dir"
    if [[ -f "$dst" ]]; then
        echo -e "  ${YELLOW}既存: ${dst} → スキップ${NC}"
        SKIPPED=$((SKIPPED + 1))
    else
        cp "$src" "$dst"
        COPIED=$((COPIED + 1))
    fi
}

# .agent/
copy_if_missing "$TEMP_DIR/repo/.agent/SETUP_GUIDE.md" ".agent/SETUP_GUIDE.md"
copy_if_missing "$TEMP_DIR/repo/.agent/rules/handoff-rules.md" ".agent/rules/handoff-rules.md"
copy_if_missing "$TEMP_DIR/repo/.agent/scripts/setup_share.sh" ".agent/scripts/setup_share.sh"
copy_if_missing "$TEMP_DIR/repo/.agent/scripts/setup_share_dbs.py" ".agent/scripts/setup_share_dbs.py"
copy_if_missing "$TEMP_DIR/repo/.agent/workflows/handoff.md" ".agent/workflows/handoff.md"
copy_if_missing "$TEMP_DIR/repo/.agent/workflows/start.md" ".agent/workflows/start.md"

# .claude/
copy_if_missing "$TEMP_DIR/repo/.claude/commands/handoff.md" ".claude/commands/handoff.md"
copy_if_missing "$TEMP_DIR/repo/.claude/commands/share.md" ".claude/commands/share.md"
copy_if_missing "$TEMP_DIR/repo/.claude/commands/setup-share.md" ".claude/commands/setup-share.md"
copy_if_missing "$TEMP_DIR/repo/.claude/hooks/session-start.sh" ".claude/hooks/session-start.sh"

# .cursor/
copy_if_missing "$TEMP_DIR/repo/.cursor/commands/handoff.md" ".cursor/commands/handoff.md"
copy_if_missing "$TEMP_DIR/repo/.cursor/commands/share.md" ".cursor/commands/share.md"
copy_if_missing "$TEMP_DIR/repo/.cursor/commands/setup-share.md" ".cursor/commands/setup-share.md"
copy_if_missing "$TEMP_DIR/repo/.cursor/hooks/session-start.sh" ".cursor/hooks/session-start.sh"
copy_if_missing "$TEMP_DIR/repo/.cursor/hooks/pre-compact.sh" ".cursor/hooks/pre-compact.sh"
copy_if_missing "$TEMP_DIR/repo/.cursor/hooks.json" ".cursor/hooks.json"
copy_if_missing "$TEMP_DIR/repo/.cursor/rules/handoff-rules.md" ".cursor/rules/handoff-rules.md"

# ディレクトリだけ確保
mkdir -p .agent/config .agent/handoff/archive

# 実行権限
chmod +x .claude/hooks/session-start.sh 2>/dev/null || true
chmod +x .cursor/hooks/session-start.sh 2>/dev/null || true
chmod +x .cursor/hooks/pre-compact.sh 2>/dev/null || true
chmod +x .agent/scripts/setup_share.sh 2>/dev/null || true
chmod +x .agent/scripts/setup_share_dbs.py 2>/dev/null || true

# --- settings.json に hooks をマージ ---
echo -e "${CYAN}[3/3]${NC} settings.json に hooks を設定中..."

if command -v python3 &> /dev/null; then
    python3 -c "
import json, os

# Claude Code
claude_settings = '.claude/settings.json'
os.makedirs('.claude', exist_ok=True)
existing = {}
if os.path.exists(claude_settings):
    with open(claude_settings) as f:
        existing = json.load(f)

if 'hooks' not in existing:
    existing['hooks'] = {}

if 'SessionStart' not in existing['hooks']:
    existing['hooks']['SessionStart'] = [{'hooks': [{'type': 'command', 'command': '.claude/hooks/session-start.sh', 'timeout': 10, 'statusMessage': '前回の引継ぎを読み込み中...'}]}]

if 'PreCompact' not in existing['hooks']:
    existing['hooks']['PreCompact'] = [{'hooks': [{'type': 'prompt', 'prompt': 'コンテキストが圧縮されます。引継ぎドキュメントを生成して新規チャットに移行しますか？'}]}]

with open(claude_settings, 'w') as f:
    json.dump(existing, f, indent=2, ensure_ascii=False)
    f.write('\n')
print('  Claude Code: hooks 設定完了')
"
else
    echo -e "  ${YELLOW}python3 が見つかりません。settings.json のhooks設定は手動で行ってください${NC}"
fi

# --- クリーンアップ ---
rm -rf "$TEMP_DIR"

# --- 完了 ---
echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}  インストール完了（${COPIED}ファイルコピー / ${SKIPPED}ファイルスキップ）${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "次のステップ:"
echo "  1. Claude Code または Cursor を開く"
echo -e "  2. AIに ${CYAN}/setup-share${NC} と入力"
echo "  3. AIの質問に答えるだけでセットアップ完了"
echo ""
