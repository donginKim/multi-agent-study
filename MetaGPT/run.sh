#!/bin/bash

# ============================================================
# MetaGPT 실행 스크립트
# 브라우저가 자동으로 열립니다
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV="$SCRIPT_DIR/.venv"

if [ ! -d "$VENV" ]; then
    echo "[ERROR] 먼저 설치를 완료해주세요: ./install.sh"
    exit 1
fi

if ! "$VENV/bin/python" -c "import metagpt" 2>/dev/null; then
    echo "[ERROR] MetaGPT가 설치되지 않았습니다. ./install.sh 를 실행해주세요."
    exit 1
fi

source "$VENV/bin/activate"

echo ""
echo "======================================================"
echo "  AI 개발팀 시작 중..."
echo "  브라우저에서 http://localhost:8501 접속하세요"
echo "  종료: Ctrl+C"
echo "======================================================"
echo ""

# 브라우저 자동 실행 (3초 후)
sleep 3 && open "http://localhost:8501" &

streamlit run "$SCRIPT_DIR/app.py" \
    --server.port 8501 \
    --server.headless false \
    --browser.gatherUsageStats false
