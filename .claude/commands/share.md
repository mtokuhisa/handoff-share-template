handoff archiveから知見を抽出し、Notionに共有してください。

## 事前準備（毎回実行）

1. `.agent/config/project.json` を読み込む
2. project.json の `share.notion_db_ids_path` が指すファイルを読み込む
3. いずれかが存在しない場合は「`.agent/scripts/setup_share.sh` を実行してください」と案内して **完全停止**

以降、project.json の値を `project.json → キー名` の記法で参照する。

## 実行手順

### Step 1: 未処理archiveの検出

`.agent/handoff/archive/` を読み込み、以下の条件で未処理ファイルを検出:
- frontmatter に `shared: true` が **ない** ファイル
- `_latest.md` で終わるファイルは **除外**（重複防止）

0件なら「未処理のarchiveはありません。」と表示して **完全停止**。

### Step 2: 2レイヤー抽出

未処理archiveを読み込み、**2レイヤー構造** で知見を抽出・分類する。

#### Layer 1: 暗黙知（3-Gateチェックリスト判定）

archiveの全アイテム（ディレクション記録 + AIの学び）を1件ずつ **3-Gateチェックリスト** で判定する。

**Gate 1: 思考の核心テスト**
> 「こういうときは、こう考える」という思考パターンが明確に読み取れるか？
- YES → Gate 2へ
- NO → Layer 2へ振り分け

**Gate 2: 4象限判定（1つ以上に該当でPASS）**

| 象限 | 判定基準 |
|------|---------|
| ① 意思決定の分岐点 | 判断・決定とその理由が明示されている（選択肢の数は不問） |
| ② 価値観が表れた瞬間 | 信念・美学・大切にしていることが判断に影響している |
| ③ 困難を乗り越えた工夫 | 課題に対するユニークな解決思考プロセスがある |
| ④ 感情が大きく動いた出来事 | 感情を伴う経験とそこからの学びがある |

- 1つ以上に該当 → Gate 3へ
- 該当なし → Layer 2へ振り分け

**Gate 3: 排除フィルタ（すべてPASSで暗黙知認定）**

| フィルタ | 排除条件（1つでも該当→Layer 2へ） |
|---------|-------------------------------|
| 3a: 抽象 vs 具体 | **場面**と**着目点**が具体的でない抽象原則（例:「対症療法より根本原因」→排除 / 「KV違反時→ルール散在を先に疑う」→通過） |
| 3b: 表面的事実 | 単なる事実の列挙・手順の説明・数値データのみ |
| 3c: 公知情報 | 一般常識・教科書的知識・公知のベストプラクティス |

**3-Gate全通過 → Layer 1（暗黙知）確定**

#### Layer 2: 知見ナレッジ

Layer 1に該当しなかったアイテム + Gate 3で排除されたアイテムを、タイプ×ドメインで分類する。

**タイプ分類:**
| タイプ | 説明 |
|--------|------|
| 判断ログ | 何を決めたか（理由・却下案つき） |
| パターン・テクニック | 再利用可能な手法・アプローチ |
| 手順・設定 | 具体的な手順・設定値 |
| 技術メモ | ツール仕様・API挙動・制限事項 |
| 発見・洞察 | 気づき・観察結果 |

**AI推奨判定（汎用性 × 実用度）:**

| 軸 | 0 | 1 | 2 |
|----|---|---|---|
| 汎用性 | セッション固有の一時的判断 | 類似状況で再利用可能 | どのPJでも適用可能 |
| 実用度 | 抽象的すぎる or 一般常識 | 方向性を示す | 即実行可能な具体情報 |

→ 汎用性≥1 AND 実用度≥1 → AI推奨ON
→ else → AI推奨OFF

#### 作業サマリー（従来通り）

archiveの「完了したこと」+「未完了」をセッション単位で圧縮し、1レコードにまとめる。

#### スコープタグ自動判定（全アイテム共通）

| タグ | 条件 |
|------|------|
| 全社 | PJ非依存の普遍的知見（設計原則、業務プロセス、汎用パターン） |
| PJ名 | 特定PJ名の言及あり or PJ固有ツール/設定（multi_select: project.json → `share.scope_tags` の値を使用） |
| プライベート | 個人ワークフロー・嗜好に限定（全社/PJ名と同時付与しない） |

複数タグルール: PJ固有だが全社にも有用 → 全社 + PJ名

#### 重複統合ルール

- 複数archiveで同じ知見が出現 → 統合して1件
- **同一セッション内**: ディレクション記録とAIの学びで同じ知見 → ディレクション記録を優先し、AIの学びは補足として統合

### Step 3: 送り先の選択

ユーザーに送り先を選択させる（ラベルは project.json → `share.send_to_labels` から取得）:
```
━━━ 送り先を選んでください ━━━
  [A] {send_to_labels.A}
  [B] {send_to_labels.B}
  [C] {send_to_labels.C}
  → デフォルト: A
```

### Step 3.5: プレビューMDの生成

抽出結果を `.agent/handoff/share_preview.md` にテーブル形式で書き出す:
- **Layer 1（暗黙知）** と **Layer 2（知見ナレッジ）** を明確に分離して表示
- 推奨列: `x` = AI推奨送信、空欄 = スキップ推奨
- ファイルを `open` コマンドで開く

### Step 4: 抽出結果の提示・選択（3方式対応）

チャットにもレイヤー別の番号付きリストを表示。AIが推奨する項目は `[x]`、推奨しないものは `[ ]`:
```
━━━ 抽出結果 ━━━

◆ Layer 1: 暗黙知（N件）
  [x] 1. タイトル [①意思決定]
        思考パターン: ...
  [x] 2. タイトル [②価値観]
        思考パターン: ...

◆ Layer 2: 知見ナレッジ（N件 推奨ON / M件 推奨OFF）
  [x] 3. タイトル [パターン] 汎1/実2
        内容: ...
  [ ] 4. タイトル [技術メモ] 汎0/実1（セッション固有のためスキップ推奨）

◆ 作業サマリー
  [x] 5. 圧縮版を1レコードにまとめて送信

━━━ 選択方法（いずれかで回答）━━━
  A) 除外ベース: 「ok」→ AI推奨をそのまま送信 / 「除外: 3,7」→ 指定番号を外す / 「追加: 2」→ 外れてるものを追加 / 「all」→ 全送信
  B) カテゴリ一括: 「暗黙知: all / 知見: skip」→ レイヤー単位で指定
  C) MDファイル編集: share_preview.md の推奨列を直接編集 → 「done」と入力
```

ユーザーの返答を待ち、選択を確定する。

**MDファイル編集方式の場合:**
- ユーザーが `done` と入力したら `.agent/handoff/share_preview.md` を再読み込み
- 推奨列が `x` の項目のみ送信対象とする
- 送信後にプレビューファイルは削除する

### Step 5: Notion MCPで送信

選択された項目を、Notion MCPを使ってDBに保存する。

**DB IDの参照先**: project.json → `share.notion_db_ids_path` が指すファイル

#### 送信先マッピング

**プロジェクト用（A選択時）:**

| レイヤー | 送信先DBキー | 備考 |
|---------|------------|------|
| Layer 1（暗黙知） | `share_project_暗黙知カード` | 暗黙知カードDB |
| Layer 2（知見ナレッジ） | `knowledge_db` | 知見ナレッジDB |
| 作業サマリー | `share_project_作業サマリー` | 作業サマリーDB |

**プライベート用（B選択時）:**

| レイヤー | 送信先DBキー | 備考 |
|---------|------------|------|
| Layer 1（暗黙知） | `share_private_暗黙知カード` | 暗黙知カードDB |
| Layer 2（知見ナレッジ） | `share_private_knowledge_db` | 知見ナレッジDB |
| 作業サマリー | `share_private_作業サマリー` | 作業サマリーDB |

**両方（C選択時）:** プロジェクト用・プライベート用の両方に送信する。

#### DBスキーマ（プロパティ名とNotion APIの型）

**暗黙知カードDB（Layer 1）:**
- タイトル (title) — 知見の1行要約
- 背景・文脈 (rich_text) — どういう経験からこの知見が生まれたか
- 適用範囲 (select) — project.json → `share.db_schemas.暗黙知カード.適用範囲_options` の値を使用
- セッション日 (date) — archiveの日付（YYYY-MM-DD）

**知見ナレッジDB（Layer 2）:**
- タイトル (title) — 知見の1行要約
- タイプ (select) — 判断ログ / パターン・テクニック / 手順・設定 / 技術メモ / 発見・洞察
- 内容 (rich_text) — 詳細説明・背景
- スコープ (multi_select) — project.json → `share.db_schemas.知見ナレッジ.スコープ_options` の値を使用
- サブドメイン (multi_select) — project.json → `share.db_schemas.知見ナレッジ.サブドメイン_options` の値を使用（空配列なら省略可）
- 汎用性 (select) — 0: セッション固有 / 1: 類似状況で再利用 / 2: どのPJでも適用
- 実用度 (select) — 0: 抽象的/常識 / 1: 方向性あり / 2: 即実行可能
- AI推奨 (checkbox) — true/false
- セッション日 (date) — archiveの日付
- 出典 (rich_text) — archiveファイル名

**作業サマリーDB:**
- タイトル (title) — セッション概要（1行）
- 完了項目 (rich_text) — 箇条書き
- 残タスク (rich_text) — 箇条書き
- プロジェクト (select) — project.json → `share.db_schemas.作業サマリー.プロジェクト_default` の値を使用
- セッション日 (date) — archiveの日付

### Step 5.5: 外部連携DB送信（オプション）

project.json → `share.fukabori.enabled` が `true` の場合のみ実行する。
`false` または未設定の場合はこのステップをスキップする。

Step 5で送信した**Layer 1（暗黙知）** を、外部連携DBにも送信する。
外部アプリ側のCustom Agentが「未処理」ステータスを検知し、ナレッジベースへの変換を自動実行する。

**送信先DB ID**: notion_db_ids.json の project.json → `share.fukabori.db_key` が指すキー

**プロパティマッピング:**

| DB プロパティ | 型 | 値 |
|-------------|-----|-----|
| タイトル | title | 暗黙知カードのタイトル（1行要約） |
| ファイル名 | rich_text | `暗黙知_{YYYYMMDD}_{テーマ}.md` 形式 |
| セッションID | rich_text | `tacit_{UNIXタイムスタンプ}` |
| 実施日時 | date | archiveのセッション日（ISO 8601） |
| 知見数 | number | 1（カードごとに1レコード） |
| ステータス | status | 「未処理」（固定） |

**ページ本文（children blocks）:**
暗黙知カードの内容をページ本文として送信する。`patch-block-children` APIで以下の2つの `paragraph` ブロックを追加:

**ブロック1: JSONメタデータ**（paragraph）
```json
{
  "filename": "暗黙知_{YYYYMMDD}_{テーマ}.md",
  "content": "(下記参照)",
  "contentType": "text/markdown",
  "sessionInfo": {
    "sessionId": "tacit_{UNIXタイムスタンプ}",
    "theme": "{暗黙知カードのタイトル}",
    "date": "{セッション日ISO 8601}",
    "insightsCount": 1,
    "source": "IDE作業セッション",
    "project": "{project.json → project.name}"
  }
}
```

**ブロック2: MD原文**（paragraph）
暗黙知カードのMarkdown原文をそのまま配置する。

**送信手順:**
1. `post-page` でプロパティのみのページを作成（childrenは含めない）
2. 作成されたページIDに対し `patch-block-children` で上記2ブロックを追加

**チャンク分割ルール（2000文字制限対応）:**
- Notion APIのrich_textは1ブロックあたり2000文字制限
- MD原文が1900文字を超える場合、改行位置で分割して複数の `paragraph` ブロックに分ける
- 改行がない長文の場合は1900文字で強制分割
- JSONメタデータは通常1ブロックに収まる

**送信失敗時:**
- エラーをログ表示するが、知見共有DB送信（Step 5）は成功扱いとする
- 「外部連携DBへの送信に失敗しました: {エラー内容}」を表示

### Step 6: archive frontmatterの更新

送信完了後、処理したarchiveファイルの先頭にfrontmatterを追記（既存のfrontmatterがあれば更新）:

```yaml
---
shared: true
shared_at: YYYY-MM-DD HH:MM
shared_to: project / private / both
---
```

### Step 7: 完了表示

「{N}件をNotionに共有しました。（Layer 1: {n1}件暗黙知 / Layer 2: {n2}件知見 / サマリー: {n3}件）」と表示。
**完全停止** — 次のアクションや選択肢は一切提示しない。

## 注意事項

- Notion MCPが利用できない場合はエラーメッセージを表示して停止
- DB IDが notion_db_ids.json に存在しない場合、「先に `.agent/scripts/setup_share.sh` を実行してください」と案内
- archiveの内容を変更するのはfrontmatterの追記のみ。本文は絶対に変更しない
- **3-Gateチェックリストはモデル非依存**: スコアリング（数値判定）ではなくYES/NO判定のため、どのAIモデルでも一貫した結果を返す
