#!/bin/bash

# ============================================================
# CAMEL 최초 1회 설치 스크립트
# ============================================================

set -e

GREEN='\033[0;32m'; BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'
log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_step()    { echo -e "\n${CYAN}▶ $1${NC}"; }

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo ""
echo "======================================================"
echo "   CAMEL AI 설치 (최초 1회)"
echo "======================================================"

if [ -d "$SCRIPT_DIR/.venv" ] && "$SCRIPT_DIR/.venv/bin/python" -c "import camel" 2>/dev/null; then
    log_success "CAMEL 이미 설치되어 있습니다. ./run.sh 를 실행하세요."
    exit 0
fi

log_step "Python 확인"
PYTHON_CMD=""
for cmd in python3.11 python3.10 python3; do
    if command -v "$cmd" &>/dev/null; then
        VERSION=$("$cmd" -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
        MAJOR=$(echo "$VERSION" | cut -d. -f1); MINOR=$(echo "$VERSION" | cut -d. -f2)
        if [ "$MAJOR" -ge 3 ] && [ "$MINOR" -ge 10 ]; then PYTHON_CMD="$cmd"; break; fi
    fi
done
[ -z "$PYTHON_CMD" ] && brew install python@3.11 && PYTHON_CMD="python3.11"
log_success "Python OK"

log_step "가상환경 생성 (.venv)"
[ ! -d "$SCRIPT_DIR/.venv" ] && "$PYTHON_CMD" -m venv "$SCRIPT_DIR/.venv"
source "$SCRIPT_DIR/.venv/bin/activate"
pip install --upgrade pip --quiet
log_success "가상환경 활성화"

log_step "CAMEL 설치"
pip install 'camel-ai[web_tools]' python-dotenv --quiet
log_success "CAMEL 설치 완료"

log_step "API 키 설정"
echo ""
echo "  [1] Anthropic (Claude)"
echo "  [2] OpenAI (GPT)"
log_info "선택 (기본값: 1):"
read -r CHOICE; CHOICE="${CHOICE:-1}"

if [ "$CHOICE" = "2" ]; then
    ENV_KEY="OPENAI_API_KEY"
    log_info "OpenAI API 키:"
else
    ENV_KEY="ANTHROPIC_API_KEY"
    log_info "Anthropic API 키:"
fi
read -r -s KEY

cat > "$SCRIPT_DIR/.env" << EOF
${ENV_KEY}=${KEY:-여기에_입력}
PROVIDER_CHOICE=${CHOICE}
EOF
echo ".env" > "$SCRIPT_DIR/.gitignore"
echo ".venv" >> "$SCRIPT_DIR/.gitignore"
log_success ".env 저장"

mkdir -p "$SCRIPT_DIR/output"

echo ""
echo "======================================================"
log_success "설치 완료! ./run.sh 로 실행하세요."
echo "======================================================"
