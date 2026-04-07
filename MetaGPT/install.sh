#!/bin/bash

# ============================================================
# MetaGPT 최초 1회 설치 스크립트
# 이후엔 run.sh만 실행하면 됩니다
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_step()    { echo -e "\n${CYAN}▶ $1${NC}"; }

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo ""
echo "======================================================"
echo "   MetaGPT 설치 (최초 1회)"
echo "======================================================"

# --------------------------------------------------------------
# 이미 설치됐는지 확인
# --------------------------------------------------------------
if [ -d "$SCRIPT_DIR/.venv" ] && "$SCRIPT_DIR/.venv/bin/python" -c "import metagpt" 2>/dev/null; then
    log_success "MetaGPT 이미 설치되어 있습니다."
    echo "  실행하려면: ./run.sh"
    exit 0
fi

# --------------------------------------------------------------
# Homebrew / Python 확인
# --------------------------------------------------------------
log_step "Homebrew 확인"
command -v brew &>/dev/null || /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
log_success "Homebrew OK"

log_step "Python 확인"
PYTHON_CMD=""
for cmd in python3.11 python3.10 python3.9 python3; do
    if command -v "$cmd" &>/dev/null; then
        VERSION=$("$cmd" -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
        MAJOR=$(echo "$VERSION" | cut -d. -f1)
        MINOR=$(echo "$VERSION" | cut -d. -f2)
        if [ "$MAJOR" -ge 3 ] && [ "$MINOR" -ge 9 ]; then
            PYTHON_CMD="$cmd"; break
        fi
    fi
done
[ -z "$PYTHON_CMD" ] && brew install python@3.11 && PYTHON_CMD="python3.11"
log_success "Python OK ($PYTHON_CMD)"

# --------------------------------------------------------------
# uv 확인
# --------------------------------------------------------------
log_step "uv 확인"
if ! command -v uv &>/dev/null; then
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
    source "$HOME/.local/bin/env" 2>/dev/null || true
fi
log_success "uv OK"

# --------------------------------------------------------------
# 공유 가상환경 생성 (MetaGPT 폴더 안에)
# --------------------------------------------------------------
log_step "공유 가상환경 생성 (.venv)"
if [ ! -d "$SCRIPT_DIR/.venv" ]; then
    uv venv "$SCRIPT_DIR/.venv" --python "$PYTHON_CMD"
fi
source "$SCRIPT_DIR/.venv/bin/activate"
log_success "가상환경 활성화"

# --------------------------------------------------------------
# MetaGPT 설치
# --------------------------------------------------------------
log_step "MetaGPT 설치 (수 분 소요)"
uv pip install "setuptools>=68.0" --quiet
uv pip install "metagpt>=0.8.0" python-dotenv streamlit "click<8.2.0" --prerelease=allow
log_success "MetaGPT 설치 완료"

# --------------------------------------------------------------
# API 키 및 config 설정
# --------------------------------------------------------------
log_step "AI 프로바이더 설정"
echo ""
echo "  [1] Anthropic (Claude)"
echo "  [2] OpenAI (GPT)"
echo ""
log_info "선택 (기본값: 1):"
read -r CHOICE
CHOICE="${CHOICE:-1}"

mkdir -p ~/.metagpt

if [ "$CHOICE" = "2" ]; then
    log_info "OpenAI API 키:"
    read -r -s KEY
    cat > ~/.metagpt/config2.yaml << EOF
llm:
  api_type: openai
  model: gpt-4o
  api_key: ${KEY:-여기에_입력}
  max_token: 4096
EOF
else
    log_info "Anthropic API 키:"
    read -r -s KEY
    cat > ~/.metagpt/config2.yaml << EOF
llm:
  api_type: anthropic
  model: claude-opus-4-6
  api_key: ${KEY:-여기에_입력}
  max_token: 4096
EOF
fi
log_success "~/.metagpt/config2.yaml 저장"

# --------------------------------------------------------------
# output 폴더 생성
# --------------------------------------------------------------
mkdir -p "$SCRIPT_DIR/output"

echo ""
echo "======================================================"
log_success "설치 완료! 이제 run.sh로 프로젝트를 시작하세요."
echo "======================================================"
echo "  ./run.sh"
echo "======================================================"
