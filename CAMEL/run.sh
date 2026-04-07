#!/bin/bash

# ============================================================
# CAMEL 실행 스크립트 (매번 사용)
# 설치: ./install.sh (최초 1회)
# 실행: ./run.sh    (매번)
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV="$SCRIPT_DIR/.venv"

if [ ! -d "$VENV" ]; then
    echo "[ERROR] 먼저 설치를 완료해주세요: ./install.sh"
    exit 1
fi

source "$VENV/bin/activate"

echo ""
echo "======================================================"
echo "  CAMEL AI - 역할극 멀티 에이전트"
echo "======================================================"
echo ""
read -r -p "프로젝트 아이디어: " IDEA
[ -z "$IDEA" ] && echo "아이디어를 입력해주세요." && exit 1

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
OUTPUT_DIR="$SCRIPT_DIR/output/$TIMESTAMP"
mkdir -p "$OUTPUT_DIR"

python - << PYEOF
import os, json, asyncio
from pathlib import Path
from dotenv import load_dotenv

load_dotenv("$SCRIPT_DIR/.env")

from camel.models import ModelFactory
from camel.types import ModelPlatformType
from camel.societies import RolePlaying

choice = os.getenv("PROVIDER_CHOICE", "1")
if choice == "2":
    platform = ModelPlatformType.OPENAI
    model_type = "gpt-4o"
else:
    platform = ModelPlatformType.ANTHROPIC
    model_type = "claude-opus-4-6"

model = ModelFactory.create(model_platform=platform, model_type=model_type)

task = """$IDEA"""

session = RolePlaying(
    assistant_role_name="시니어 풀스택 개발자",
    user_role_name="제품 기획자",
    task_prompt=task,
    model=model,
    with_task_specify=True,
)

print(f"\n태스크: {task}\n" + "="*60)
logs = []
user_response = None

for turn in range(15):
    assistant_response, user_response = session.step(user_response)
    print(f"\n[기획자] {user_response.msg.content}")
    print(f"\n[개발자] {assistant_response.msg.content}")
    print("-"*40)
    logs.append({
        "turn": turn + 1,
        "planner": user_response.msg.content,
        "developer": assistant_response.msg.content,
    })
    if "CAMEL_TASK_DONE" in assistant_response.msg.content:
        break

Path("$OUTPUT_DIR/conversation.json").write_text(
    json.dumps(logs, ensure_ascii=False, indent=2), encoding="utf-8"
)
print(f"\n대화 저장 완료: $OUTPUT_DIR/conversation.json")
PYEOF

echo ""
echo "======================================================"
echo "  완료! 결과물: $OUTPUT_DIR"
echo "======================================================"
