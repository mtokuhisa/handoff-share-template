# handoff/share セットアップガイド

## これは何？

AIセッション間の引継ぎ（handoff）と知見共有（share）の仕組み。

- **handoff**: セッション終了時に引継ぎを生成 → 次のセッションで自動ロード
- **share**: 引継ぎ記録から知見を抽出 → Notionに分類・保存

## セットアップ方法

### 新規プロジェクト

1. テンプレートをクローン
2. AIに `/setup-share` と入力
3. AIの質問に答える（プロジェクト名、NotionページURL等）
4. IDE再起動

以上。AIが project.json作成、MCP設定、Notion DB作成を全部やります。

### 既存プロジェクトに追加

1. テンプレートのファイル一式をコピー（下記「テンプレートファイル」参照）
2. AIに `/setup-share` と入力
3. AIの質問に答える
4. IDE再起動

既存ファイルは上書きされません。不足分だけ補完されます。

## 前提条件

- Node.js（npx が使えること）
- Python 3 + requests
- Notion API トークン（[Integration作成手順](https://developers.notion.com/docs/create-a-notion-integration)）
- Notion親ページ（Integration にページ共有が必要）

## 使い方

| コマンド | いつ使う | 何が起きる |
|---------|---------|-----------|
| `/setup-share` | 初回のみ | セットアップ（AI対話式） |
| `/handoff` | セッション終了時 | 引継ぎドキュメント生成 |
| `/share` | 知見を蓄積したい時 | Notionに送信 |

セッション開始時は自動で前回の引継ぎをロード（hook設定済み）。

## テンプレートファイル一覧

既存プロジェクトにコピーするファイル:

```
.agent/
├── config/           ← project.jsonは /setup-share が生成
├── handoff/archive/  ← 空ディレクトリ
├── rules/handoff-rules.md
├── scripts/setup_share.sh, setup_share_dbs.py
└── workflows/handoff.md, start.md

.claude/
├── commands/handoff.md, share.md, setup-share.md
├── hooks/session-start.sh
└── settings.json     ← hooks設定込み

.cursor/
├── commands/handoff.md, share.md, setup-share.md
├── hooks/session-start.sh, pre-compact.sh
└── rules/handoff-rules.md
```

## トラブルシューティング

| 症状 | AIに言うこと |
|------|-------------|
| `/handoff` が動かない | 「handoffが動かない、settings.jsonのhooks確認して」 |
| 引継ぎが自動ロードされない | 「session-start hookが動いてない」 |
| `/share` でエラー | 「shareのセットアップ状態を確認して」 |
| Notion送信失敗 | 「NOTION_TOKENが設定されてるか確認して」 |
