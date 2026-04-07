#!/bin/bash

# ============================================================
# AutoGen 실행 스크립트 (매번 사용)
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

cd "$SCRIPT_DIR"
python main.py
