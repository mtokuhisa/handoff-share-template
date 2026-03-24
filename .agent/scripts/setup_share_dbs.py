#!/usr/bin/env python3
"""
/share コマンド用 Notion DB 構築スクリプト（汎用版）

知見共有用の3つのDB（暗黙知カード / 知見ナレッジ / 作業サマリー）を作成し、
DB IDを .agent/config/notion_db_ids.json に保存する。
プロジェクト用・プライベート用の2セット対応。

使い方:
  python3 setup_share_dbs.py --project-page <PAGE_ID> [--private-page <PAGE_ID>]

  --project-page: チーム共有用の親ページID
  --private-page: 個人用の親ページID（省略可）
  --project-only: プロジェクト用のみ作成
  --private-only: プライベート用のみ作成
"""

import argparse
import json
import os
import sys
import time
import requests
from pathlib import Path

# -- プロジェクト設定の読み込み --
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parents[1]  # .agent/scripts/ → リポジトリルート
PROJECT_JSON_PATH = PROJECT_ROOT / ".agent" / "config" / "project.json"

if not PROJECT_JSON_PATH.exists():
    print(f"project.json が見つかりません: {PROJECT_JSON_PATH}")
    print("先に .agent/config/project.json を作成してください。")
    sys.exit(1)

with open(PROJECT_JSON_PATH) as f:
    PROJECT_CONFIG = json.load(f)

PROJECT_NAME = PROJECT_CONFIG.get("project", {}).get("name", "MyProject")

# DB ID の出力先
DB_IDS_REL_PATH = PROJECT_CONFIG.get("share", {}).get(
    "notion_db_ids_path", ".agent/config/notion_db_ids.json"
)
DB_IDS_PATH = PROJECT_ROOT / DB_IDS_REL_PATH

# -- Notion API 設定 --
NOTION_API_KEY = os.environ.get("NOTION_TOKEN") or os.environ.get("NOTION_API_KEY")
if not NOTION_API_KEY:
    # フォールバック: .claude/settings.local.json
    settings_path = PROJECT_ROOT / ".claude" / "settings.local.json"
    if settings_path.exists():
        with open(settings_path) as f:
            settings = json.load(f)
        NOTION_API_KEY = (
            settings.get("mcpServers", {})
            .get("notion", {})
            .get("env", {})
            .get("NOTION_API_KEY")
        )

if not NOTION_API_KEY:
    print("NOTION_TOKEN or NOTION_API_KEY not found")
    print("環境変数 NOTION_TOKEN を設定するか、setup_share.sh を使ってください。")
    sys.exit(1)

NOTION_VERSION = "2022-06-28"
BASE_URL = "https://api.notion.com/v1"
HEADERS = {
    "Authorization": f"Bearer {NOTION_API_KEY}",
    "Content-Type": "application/json",
    "Notion-Version": NOTION_VERSION,
}


def api_call(method, endpoint, data=None):
    """Notion API call with rate limit handling."""
    url = f"{BASE_URL}/{endpoint}"
    for attempt in range(3):
        if method == "POST":
            resp = requests.post(url, headers=HEADERS, json=data)
        elif method == "GET":
            resp = requests.get(url, headers=HEADERS)
        else:
            raise ValueError(f"Unknown method: {method}")

        if resp.status_code == 429:
            wait = int(resp.headers.get("Retry-After", 2))
            print(f"  Rate limited, waiting {wait}s...")
            time.sleep(wait)
            continue
        if resp.status_code >= 400:
            print(f"  API Error {resp.status_code}: {resp.text[:300]}")
            return None
        return resp.json()
    return None


def rich_text(text):
    return [{"type": "text", "text": {"content": text}}]


# -- DB スキーマ定義（新3DB構成）--
# project.json から動的に select options を取得
share_config = PROJECT_CONFIG.get("share", {})
db_schemas_config = share_config.get("db_schemas", {})

適用範囲_options = db_schemas_config.get("暗黙知カード", {}).get(
    "適用範囲_options", ["プロジェクト固有", "共通", "全プロジェクト"]
)
スコープ_options = db_schemas_config.get("知見ナレッジ", {}).get(
    "スコープ_options", ["全社", PROJECT_NAME, "プライベート"]
)
サブドメイン_options = db_schemas_config.get("知見ナレッジ", {}).get(
    "サブドメイン_options", []
)

COLORS = ["blue", "green", "gray", "yellow", "red", "orange", "purple", "pink"]

def make_select_options(names):
    return [{"name": n, "color": COLORS[i % len(COLORS)]} for i, n in enumerate(names)]


DB_SCHEMAS = {
    "暗黙知カード": {
        "emoji": "💡",
        "properties": {
            "タイトル": {"title": {}},
            "背景・文脈": {"rich_text": {}},
            "適用範囲": {
                "select": {"options": make_select_options(適用範囲_options)}
            },
            "セッション日": {"date": {}},
        },
    },
    "知見ナレッジ": {
        "emoji": "📚",
        "properties": {
            "タイトル": {"title": {}},
            "タイプ": {
                "select": {
                    "options": make_select_options(
                        ["判断ログ", "パターン・テクニック", "手順・設定", "技術メモ", "発見・洞察"]
                    )
                }
            },
            "内容": {"rich_text": {}},
            "スコープ": {
                "multi_select": {"options": make_select_options(スコープ_options)}
            },
            **(
                {
                    "サブドメイン": {
                        "multi_select": {
                            "options": make_select_options(サブドメイン_options)
                        }
                    }
                }
                if サブドメイン_options
                else {}
            ),
            "汎用性": {
                "select": {
                    "options": [
                        {"name": "0: セッション固有", "color": "gray"},
                        {"name": "1: 類似状況で再利用", "color": "yellow"},
                        {"name": "2: どのPJでも適用", "color": "green"},
                    ]
                }
            },
            "実用度": {
                "select": {
                    "options": [
                        {"name": "0: 抽象的/常識", "color": "gray"},
                        {"name": "1: 方向性あり", "color": "yellow"},
                        {"name": "2: 即実行可能", "color": "green"},
                    ]
                }
            },
            "AI推奨": {"checkbox": {}},
            "セッション日": {"date": {}},
            "出典": {"rich_text": {}},
        },
    },
    "作業サマリー": {
        "emoji": "📝",
        "properties": {
            "タイトル": {"title": {}},
            "完了項目": {"rich_text": {}},
            "残タスク": {"rich_text": {}},
            "プロジェクト": {
                "select": {"options": make_select_options([PROJECT_NAME])}
            },
            "セッション日": {"date": {}},
        },
    },
}

# DB キーのマッピング（プロジェクト用 / プライベート用）
DB_KEY_MAP = {
    "share_project": {
        "暗黙知カード": "share_project_暗黙知カード",
        "知見ナレッジ": "knowledge_db",
        "作業サマリー": "share_project_作業サマリー",
    },
    "share_private": {
        "暗黙知カード": "share_private_暗黙知カード",
        "知見ナレッジ": "share_private_knowledge_db",
        "作業サマリー": "share_private_作業サマリー",
    },
}


def create_section_page(parent_page_id, title, description):
    """Create a section page."""
    data = {
        "parent": {"type": "page_id", "page_id": parent_page_id},
        "icon": {"type": "emoji", "emoji": "🧠"},
        "properties": {"title": {"title": rich_text(title)}},
        "children": [
            {
                "object": "block",
                "type": "paragraph",
                "paragraph": {"rich_text": rich_text(description)},
            }
        ],
    }
    result = api_call("POST", "pages", data)
    if not result:
        print(f"  Failed to create section page: {title}")
        return None
    page_id = result["id"]
    print(f"  Created section page '{title}': {page_id}")
    return page_id


def create_db(parent_page_id, db_name, schema):
    """Create a single Notion database."""
    data = {
        "parent": {"type": "page_id", "page_id": parent_page_id},
        "icon": {"type": "emoji", "emoji": schema["emoji"]},
        "title": rich_text(db_name),
        "properties": schema["properties"],
    }
    result = api_call("POST", "databases", data)
    if not result:
        print(f"  Failed to create DB: {db_name}")
        return None
    db_id = result["id"]
    print(f"  Created DB '{db_name}': {db_id}")
    return db_id


def create_db_set(parent_page_id, section_title, section_desc, key_prefix):
    """Create a section page and 3 DBs under it."""
    print(f"\n--- Creating {section_title} ---")

    # Create section page
    section_id = create_section_page(parent_page_id, section_title, section_desc)
    if not section_id:
        return {}
    time.sleep(0.5)

    # Create 3 DBs
    ids = {}
    key_map = DB_KEY_MAP[key_prefix]
    for db_name, schema in DB_SCHEMAS.items():
        db_id = create_db(section_id, db_name, schema)
        if db_id:
            ids[key_map[db_name]] = db_id
        time.sleep(0.5)

    # Store section page ID
    ids[f"{key_prefix}_section_page"] = section_id
    return ids


def main():
    parser = argparse.ArgumentParser(description="/share command Notion DB setup")
    parser.add_argument("--project-page", required=True, help="Project parent page ID")
    parser.add_argument("--private-page", help="Private parent page ID")
    parser.add_argument("--project-only", action="store_true")
    parser.add_argument("--private-only", action="store_true")
    args = parser.parse_args()

    print("=" * 50)
    print(f"/share Notion DB Setup — {PROJECT_NAME}")
    print("=" * 50)

    # Connection test
    print("\nConnection test...")
    test = api_call("GET", f"pages/{args.project_page}")
    if not test:
        print("Failed to access project page. Check NOTION_TOKEN and page permissions.")
        sys.exit(1)
    print("  Connection OK")

    new_ids = {}

    # Project DBs
    if not args.private_only:
        project_ids = create_db_set(
            args.project_page,
            "知見共有",
            f"/share コマンドから共有された知見（{PROJECT_NAME} チーム共有用）",
            "share_project",
        )
        new_ids.update(project_ids)

    # Private DBs
    if not args.project_only and args.private_page:
        test_private = api_call("GET", f"pages/{args.private_page}")
        if not test_private:
            print("\nWarning: Cannot access private page. Skipping private DBs.")
        else:
            private_ids = create_db_set(
                args.private_page,
                "知見メモ",
                "/share コマンドから共有された知見（個人用）",
                "share_private",
            )
            new_ids.update(private_ids)

    # Save to notion_db_ids.json (merge with existing)
    DB_IDS_PATH.parent.mkdir(parents=True, exist_ok=True)
    existing_ids = {}
    if DB_IDS_PATH.exists():
        with open(DB_IDS_PATH) as f:
            existing_ids = json.load(f)

    existing_ids.update(new_ids)

    with open(DB_IDS_PATH, "w") as f:
        json.dump(existing_ids, f, indent=2, ensure_ascii=False)

    # Summary
    print("\n" + "=" * 50)
    print("Setup complete")
    print("=" * 50)
    for key, value in new_ids.items():
        print(f"  {key}: {value}")
    print(f"\n  Saved to: {DB_IDS_PATH}")


if __name__ == "__main__":
    main()
