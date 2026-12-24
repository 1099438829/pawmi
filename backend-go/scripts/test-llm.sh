#!/usr/bin/env bash
# 真实模型联调自检：先启动后端（已在 backend-go/.env 配好 LLM_API_KEY 等），然后执行本脚本。
# - /health 的 llm_mock=false 说明已走真实模型（否则仍是演示回复）
# - 再用 stream=false 打一轮聊天验证完整链路（鉴权->组装提示词->LLM->回复/兜底）
set -euo pipefail
BASE="${BASE:-http://127.0.0.1:8080/api/v1}"
echo "== health =="
curl -s "$BASE/../health" || curl -s "http://127.0.0.1:${PORT:-8080}/health"
echo
TOKEN=$(curl -s -X POST "$BASE/auth/login" -H 'Content-Type: application/json' \
  -d '{"phone":"13800000002","timezone":"Asia/Shanghai","region":"CN"}' | python3 -c "import sys,json;print(json.load(sys.stdin).get('token',''))")
if [ -z "$TOKEN" ]; then echo "login failed, is backend running?"; exit 1; fi
echo "== chat (stream=false) =="
curl -s -X POST "$BASE/chat/messages?stream=false" -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d '{"content":"今天好累，想睡觉"}'
echo
echo "提示：若 llm_mock=true，请在 backend-go/.env 填 LLM_API_KEY（见 .env.example）后重启后端。"
