#!/bin/bash

# ============================================================
# AI 개발팀 - 더블클릭으로 시작
# 설치가 안 되어 있으면 자동 설치 후 실행
# ============================================================

# 이 파일이 있는 폴더로 이동
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[준비중]${NC} $1"; }
log_step()    { echo -e "\n${CYAN}▶ $1${NC}"; }

echo ""
echo "======================================================"
echo "   🤖 AI 개발팀"
echo "======================================================"

# ── 이미 설치되어 있으면 바로 실행 ───────────────────────────
if [ -d "$SCRIPT_DIR/.venv" ] && \
   "$SCRIPT_DIR/.venv/bin/python" -c "import metagpt, streamlit" 2>/dev/null; then

    log_success "설치 확인 완료. 브라우저를 실행합니다..."
    source "$SCRIPT_DIR/.venv/bin/activate"
    sleep 2 && open "http://localhost:8501" &
    streamlit run "$SCRIPT_DIR/app.py" \
        --server.port 8501 \
        --server.headless false \
        --browser.gatherUsageStats false
    exit 0
fi

# ── 최초 설치 ─────────────────────────────────────────────────
echo ""
echo "  처음 실행이라 자동 설치를 진행합니다."
echo "  약 5~10분 소요됩니다. 잠시 기다려주세요."
echo ""

# Homebrew
log_step "Homebrew 확인"
if ! command -v brew &>/dev/null; then
    log_warning "Homebrew 설치 중..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
log_success "Homebrew OK"

# Python
log_step "Python 확인"
PYTHON_CMD=""
for cmd in python3.11 python3.10 python3.9 python3; do
    if command -v "$cmd" &>/dev/null; then
        VER=$("$cmd" -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
        MAJ=$(echo "$VER" | cut -d. -f1); MIN=$(echo "$VER" | cut -d. -f2)
        if [ "$MAJ" -ge 3 ] && [ "$MIN" -ge 9 ]; then PYTHON_CMD="$cmd"; break; fi
    fi
done
if [ -z "$PYTHON_CMD" ]; then
    log_warning "Python 3.11 설치 중..."
    brew install python@3.11
    PYTHON_CMD="python3.11"
fi
log_success "Python OK ($PYTHON_CMD)"

# uv
log_step "uv 패키지 매니저 확인"
if ! command -v uv &>/dev/null; then
    log_warning "uv 설치 중..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
    source "$HOME/.local/bin/env" 2>/dev/null || true
fi
log_success "uv OK"

# 가상환경
log_step "가상환경 생성"
if [ ! -d "$SCRIPT_DIR/.venv" ]; then
    uv venv "$SCRIPT_DIR/.venv" --python "$PYTHON_CMD"
fi
source "$SCRIPT_DIR/.venv/bin/activate"
log_success "가상환경 OK"

# 패키지 설치
log_step "AI 패키지 설치 중 (5~10분 소요)"
uv pip install "setuptools>=68.0" --quiet
uv pip install "metagpt>=0.8.0" streamlit python-dotenv "click<8.2.0" --prerelease=allow
log_success "패키지 설치 완료"

# API 키 설정
log_step "AI 모델 설정"
echo ""
echo "  사용할 AI를 선택하세요:"
echo "  [1] Anthropic (Claude) - 권장"
echo "  [2] OpenAI (GPT-4o)"
echo "  [3] Google (Gemini)"
echo ""
read -r -p "  선택 (기본값: 1): " CHOICE
CHOICE="${CHOICE:-1}"

mkdir -p ~/.metagpt

if [ "$CHOICE" = "2" ]; then
    echo ""
    read -r -p "  OpenAI API 키 (https://platform.openai.com): " -s KEY
    echo ""
    cat > ~/.metagpt/config2.yaml << EOF
llm:
  api_type: openai
  model: gpt-4o
  api_key: ${KEY}
  max_token: 4096
EOF
elif [ "$CHOICE" = "3" ]; then
    echo ""
    read -r -p "  Google API 키 (https://aistudio.google.com): " -s KEY
    echo ""
    cat > ~/.metagpt/config2.yaml << EOF
llm:
  api_type: google
  model: gemini-1.5-pro
  api_key: ${KEY}
  max_token: 4096
EOF
else
    echo ""
    read -r -p "  Anthropic API 키 (https://console.anthropic.com): " -s KEY
    echo ""
    cat > ~/.metagpt/config2.yaml << EOF
llm:
  api_type: anthropic
  model: claude-opus-4-6
  api_key: ${KEY}
  max_token: 4096
EOF
fi

mkdir -p "$SCRIPT_DIR/output"
log_success "설정 완료"

# 실행
echo ""
echo "======================================================"
log_success "설치 완료! 브라우저를 실행합니다..."
echo "======================================================"
echo ""

sleep 2 && open "http://localhost:8501" &
streamlit run "$SCRIPT_DIR/app.py" \
    --server.port 8501 \
    --server.headless false \
    --browser.gatherUsageStats false
