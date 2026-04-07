#!/bin/bash

# ============================================================
# AutoGen 최초 1회 설치 스크립트
# ============================================================

set -e

GREEN='\033[0;32m'; BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'
log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_step()    { echo -e "\n${CYAN}▶ $1${NC}"; }

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo ""
echo "======================================================"
echo "   AutoGen 설치 (최초 1회)"
echo "======================================================"

if [ -d "$SCRIPT_DIR/.venv" ] && "$SCRIPT_DIR/.venv/bin/python" -c "import autogen_agentchat" 2>/dev/null; then
    log_success "AutoGen 이미 설치되어 있습니다. ./run.sh 를 실행하세요."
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

log_step "AutoGen + 프로바이더 설치"
echo ""
echo "  사용할 AI 프로바이더 선택 (복수 가능, 예: 1 2):"
echo "  [1] Anthropic (Claude)"
echo "  [2] OpenAI (GPT)"
echo "  [3] Google (Gemini)"
echo "  [4] Ollama (로컬)"
log_info "선택 (기본값: 1):"
read -r PROVIDER_INPUT
PROVIDER_INPUT="${PROVIDER_INPUT:-1}"

EXTRAS=""
for p in $PROVIDER_INPUT; do
    case $p in
        1) EXTRAS="${EXTRAS}anthropic," ;;
        2) EXTRAS="${EXTRAS}openai," ;;
        3) EXTRAS="${EXTRAS}openai," ;;
        4) EXTRAS="${EXTRAS}ollama," ;;
    esac
done
EXTRAS="${EXTRAS%,}"

pip install -U autogen-agentchat "autogen-ext[${EXTRAS}]" python-dotenv --quiet
log_success "AutoGen 설치 완료"

log_step "API 키 설정"
ENV_CONTENT=""
DEFAULT_PROVIDER=""

for p in $PROVIDER_INPUT; do
    case $p in
        1)
            log_info "Anthropic API 키:"; read -r -s K
            ENV_CONTENT="${ENV_CONTENT}ANTHROPIC_API_KEY=${K:-여기에_입력}\n"
            [ -z "$DEFAULT_PROVIDER" ] && DEFAULT_PROVIDER="anthropic"
            ;;
        2)
            log_info "OpenAI API 키:"; read -r -s K
            ENV_CONTENT="${ENV_CONTENT}OPENAI_API_KEY=${K:-여기에_입력}\n"
            [ -z "$DEFAULT_PROVIDER" ] && DEFAULT_PROVIDER="openai"
            ;;
        3)
            log_info "Google API 키:"; read -r -s K
            ENV_CONTENT="${ENV_CONTENT}GOOGLE_API_KEY=${K:-여기에_입력}\n"
            [ -z "$DEFAULT_PROVIDER" ] && DEFAULT_PROVIDER="google"
            ;;
        4)
            ENV_CONTENT="${ENV_CONTENT}OLLAMA_BASE_URL=http://localhost:11434\n"
            [ -z "$DEFAULT_PROVIDER" ] && DEFAULT_PROVIDER="ollama"
            ;;
    esac
done

printf "${ENV_CONTENT}" > "$SCRIPT_DIR/.env"
echo ".env" > "$SCRIPT_DIR/.gitignore"
echo ".venv" >> "$SCRIPT_DIR/.gitignore"

# config.py 생성
cat > "$SCRIPT_DIR/config.py" << PYEOF
AGENT_CONFIG = {
    "planner":   {"provider": "${DEFAULT_PROVIDER}", "model": "claude-opus-4-6" if "${DEFAULT_PROVIDER}" == "anthropic" else "gpt-4o"},
    "developer": {"provider": "${DEFAULT_PROVIDER}", "model": "claude-sonnet-4-6" if "${DEFAULT_PROVIDER}" == "anthropic" else "gpt-4o-mini"},
    "reviewer":  {"provider": "${DEFAULT_PROVIDER}", "model": "claude-opus-4-6" if "${DEFAULT_PROVIDER}" == "anthropic" else "gpt-4o"},
}
PYEOF

mkdir -p "$SCRIPT_DIR/output"
log_success "설정 완료"

echo ""
echo "======================================================"
log_success "설치 완료! ./run.sh 로 실행하세요."
echo "======================================================"
