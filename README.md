# handoff/share テンプレート

AIセッション間の引継ぎ（handoff）と知見共有（share）を、任意のプロジェクトに導入するテンプレート。

## インストール

プロジェクトのルートで:

```bash
bash <(curl -sL https://raw.githubusercontent.com/mtokuhisa/handoff-share-template/main/install.sh)
```

## セットアップ

Claude Code または Cursor を開いて:

```
/setup-share
```

AIが対話的にセットアップします（プロジェクト名、Notion設定等）。

## 使い方

| コマンド | いつ | 何が起きる |
|---------|------|-----------|
| `/handoff` | セッション終了時 | 引継ぎドキュメント生成 |
| `/share` | 知見を蓄積したい時 | Notionに送信 |

セッション開始時は前回の引継ぎを自動ロード。

## 前提条件

- Node.js（npx）
- Python 3 + requests
- Notion APIトークン（[作成手順](https://developers.notion.com/docs/create-a-notion-integration)）
