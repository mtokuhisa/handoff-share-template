#!/bin/bash
# SessionStart hook: 前回の引継ぎドキュメントを出力
LATEST="$(dirname "$0")/../../.agent/handoff/latest.md"
if [ -f "$LATEST" ]; then
  echo "=== 前回セッション引継ぎ ==="
  cat "$LATEST"
  echo "=== 引継ぎここまで ==="
fi
