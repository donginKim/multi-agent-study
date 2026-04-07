#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

if [ -d ".venv" ] && .venv/bin/python -c "import streamlit" 2>/dev/null; then
    source .venv/bin/activate
    sleep 2 && open "http://localhost:8501" &
    streamlit run app.py --server.port 8501 --browser.gatherUsageStats false
else
    echo "설치가 필요합니다. ./install.sh 를 먼저 실행해주세요."
    read -r -p "지금 설치하시겠습니까? (y/n): " yn
    if [ "$yn" = "y" ]; then
        bash "$SCRIPT_DIR/install.sh"
    fi
fi
