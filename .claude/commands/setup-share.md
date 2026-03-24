このプロジェクトに handoff/share の仕組みをセットアップしてください。

## セットアップの流れ

AIが以下を順番に実行する。ユーザーへの質問は最小限にまとめ、1回の対話で完了させる。

### Step 0: 状態判定

現在のプロジェクトの状態を判定する:

- `.agent/config/project.json` が存在する → **既にセットアップ済み**の可能性。内容を読んで「既にセットアップ済みです。再セットアップしますか？」と確認
- `.agent/` ディレクトリが存在しない → **新規セットアップ**
- `.agent/` はあるが `config/project.json` がない → **部分的にセットアップ済み**。不足分を補完

### Step 1: 情報収集（1回で聞く）

ユーザーに以下をまとめて質問する:

```
━━━ handoff/share セットアップ ━━━

以下の情報を教えてください:

1. プロジェクト名（英数字推奨）:
   例: MyProject, USJバナーPoC

2. 表示用ラベル（日本語OK、省略可）:
   例: マイプロジェクト

3. Notion APIトークン（省略可 — 環境変数 NOTION_TOKEN に設定済みならスキップ）:

4. Notionの親ページURL or ID:
   - チーム共有用（必須）:
   - プライベート用（省略可）:

5. このプロジェクトで使うスコープタグ（カンマ区切り、省略可）:
   デフォルト: 全社, {プロジェクト名}
   例: 全社, AI開発, USJバナーPoC
```

**省略された項目はデフォルト値を使用する。**

### Step 2: ディレクトリ構造の作成

以下のディレクトリ・ファイルが存在しない場合のみ作成する（既存ファイルは上書きしない）:

```
.agent/
├── config/
│   └── (project.json は Step 3 で作成)
├── handoff/
│   └── archive/
├── rules/
│   └── handoff-rules.md
├── scripts/
│   ├── setup_share.sh
│   └── setup_share_dbs.py
└── workflows/
```

**handoff-rules.md のテンプレート内容:**

```markdown
# セッション引継ぎルール（handoff）

## コンテキスト残量の先行検知

以下のいずれかに該当したら、作業の区切りで引継ぎを提案する:
- ツール呼び出し回数が30回を超えた
- 大量のファイル読み込み（累計10ファイル以上）
- 長い会話ターン（15往復超）
- 大規模な編集作業（10箇所以上のファイル変更）

## キーワード検知トリガー

「引継ぎ」「handoff」「今日はここまで」等を検知 → 確認

## 新セッション開始時

`.agent/handoff/latest.md` が存在する場合、自動的に読み込んで前回の文脈を把握する
```

### Step 3: project.json の生成

Step 1 の回答をもとに `.agent/config/project.json` を生成する。

テンプレート:
```json
{
  "version": "1.0",
  "project": {
    "name": "{Step1の回答}",
    "label": "{Step1の回答 or name}"
  },
  "share": {
    "notion_db_ids_path": ".agent/config/notion_db_ids.json",
    "scope_tags": ["{Step1の回答}"],
    "send_to_labels": {
      "A": "{label}（チームに共有）",
      "B": "プライベートページ（自分だけ）",
      "C": "両方"
    },
    "db_schemas": {
      "暗黙知カード": {
        "適用範囲_options": ["プロジェクト固有", "共通", "全プロジェクト"]
      },
      "知見ナレッジ": {
        "スコープ_options": ["{scope_tagsと同じ}", "プライベート"],
        "サブドメイン_options": []
      },
      "作業サマリー": {
        "プロジェクト_default": "{name}"
      }
    },
    "fukabori": {
      "enabled": false,
      "db_key": "fukabori_log"
    }
  }
}
```

### Step 4: IDE設定

#### Claude Code（`.claude/`）

1. `.claude/commands/handoff.md` が存在しない場合 → テンプレートリポジトリ（このファイルと同階層）からコピー。存在するなら「既存のhandoff.mdを使用します」と表示
2. `.claude/commands/share.md` が存在しない場合 → テンプレートからコピー
3. `.claude/hooks/session-start.sh` を作成（実行権限付与）:
   ```bash
   #!/bin/bash
   LATEST="$(dirname "$0")/../../.agent/handoff/latest.md"
   if [ -f "$LATEST" ]; then
     echo "=== 前回セッション引継ぎ ==="
     cat "$LATEST"
     echo "=== 引継ぎここまで ==="
   fi
   ```
4. `.claude/settings.json` に hooks セクションをマージ（既存の設定を壊さない）:
   ```json
   {
     "hooks": {
       "PreCompact": [{"hooks": [{"type": "prompt", "prompt": "コンテキストが圧縮されます。引継ぎドキュメントを生成して新規チャットに移行しますか？"}]}],
       "SessionStart": [{"hooks": [{"type": "command", "command": ".claude/hooks/session-start.sh", "timeout": 10, "statusMessage": "前回の引継ぎを読み込み中..."}]}]
     }
   }
   ```

#### Cursor（`.cursor/`）— 同等の設定を作成

### Step 5: Notion MCP 設定

1. 環境変数 `NOTION_TOKEN` が設定されているか確認
2. 未設定なら Step 1 で取得したトークンを `~/.zshrc`（or `~/.bashrc`）に追記
3. `.claude/settings.json` に Notion MCP サーバー設定をマージ:
   ```json
   {
     "mcpServers": {
       "notion": {
         "command": "npx",
         "args": ["-y", "@notionhq/notion-mcp-server"],
         "env": {"NOTION_API_KEY": "${NOTION_TOKEN}"}
       }
     }
   }
   ```
4. `.cursor/mcp.json` にも同様にマージ

### Step 6: Notion DB 作成

`setup_share_dbs.py` を実行して Notion DB を作成する:

```bash
NOTION_TOKEN="{トークン}" python3 .agent/scripts/setup_share_dbs.py \
  --project-page "{チーム用ページID}" \
  [--private-page "{プライベート用ページID}"]
```

**ページURLからIDを抽出**: `https://notion.so/xxx/タイトル-{32桁hex}` → 最後の32桁をハイフン区切りUUIDに変換

### Step 7: .gitignore 確認

以下のエントリが `.gitignore` に存在しない場合のみ追記:
- `notion_db_ids.json`
- `.claude/settings.local.json`

### Step 8: 完了報告

```
━━━ セットアップ完了 ━━━

✓ プロジェクト設定: .agent/config/project.json
✓ handoff: /handoff コマンド + SessionStart hook
✓ share: /share コマンド + Notion DB {N}個作成
✓ MCP: Notion MCP 設定済み

使い方:
  - セッション終了時: /handoff
  - 知見をNotionに共有: /share
  - 次のセッション開始時は自動で前回の引継ぎをロード

※ IDE（Claude Code / Cursor）を再起動してhooksを有効化してください
```

**完全停止** — 次のアクションは提示しない。

## 既存プロジェクトへの適応

既存プロジェクトで実行された場合（ファイルが部分的に存在する場合）:
- 既存ファイルは **絶対に上書きしない**
- 不足ファイルのみ作成する
- settings.json への追記は **マージ方式**（既存設定を保持）
- 既存の `.agent/handoff/archive/` があればそのまま活用
- project.json が既に存在する場合は内容を確認して「既存設定を使用しますか？」と確認

## 注意事項

- Notion APIトークンはチャットに表示しない（受け取ったら即座に環境変数に設定）
- ページIDの入力はURL貼り付けでもOK（AIが自動抽出）
- Python requests が未インストールの場合は `pip3 install requests` を実行
