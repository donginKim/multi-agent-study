#!/bin/bash

# ============================================================
# MetaGPT 자동 설치 스크립트 (macOS 기준)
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
log_error()   { echo -e "${RED}[ERROR]${NC} $1"; }
log_step()    { echo -e "\n${CYAN}▶ $1${NC}"; }

echo ""
echo "======================================================"
echo "   MetaGPT 자동 설치 스크립트 (macOS)"
echo "======================================================"
echo ""

# --------------------------------------------------------------
# 1. 프로젝트 폴더
# --------------------------------------------------------------
log_step "프로젝트 설정"
log_info "프로젝트 이름 (기본값: my-metagpt-project):"
read -r PROJECT_NAME
PROJECT_NAME="${PROJECT_NAME:-my-metagpt-project}"

if [ -d "$PROJECT_NAME" ]; then
    log_warning "'$PROJECT_NAME' 이미 존재합니다. 계속할까요? (y/n):"
    read -r CONFIRM
    [ "$CONFIRM" != "y" ] && exit 0
else
    mkdir -p "$PROJECT_NAME"
    log_success "폴더 생성: $PROJECT_NAME"
fi
cd "$PROJECT_NAME"

# --------------------------------------------------------------
# 2. AI 프로바이더 선택
# --------------------------------------------------------------
log_step "AI 프로바이더 선택"
echo ""
echo "  [1] Anthropic (Claude) - claude-opus-4-6 권장"
echo "  [2] OpenAI (GPT)       - gpt-4o 권장"
echo ""
log_info "선택 (기본값: 1):"
read -r PROVIDER_CHOICE
PROVIDER_CHOICE="${PROVIDER_CHOICE:-1}"

# --------------------------------------------------------------
# 3. Homebrew 확인
# --------------------------------------------------------------
log_step "Homebrew 확인"
if ! command -v brew &>/dev/null; then
    log_warning "Homebrew 없음. 설치합니다..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
log_success "Homebrew: $(brew --version | head -1)"

# --------------------------------------------------------------
# 4. Python 확인
# --------------------------------------------------------------
log_step "Python 확인"
PYTHON_CMD=""
for cmd in python3.11 python3.10 python3.9 python3; do
    if command -v "$cmd" &>/dev/null; then
        VERSION=$("$cmd" -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
        MAJOR=$(echo "$VERSION" | cut -d. -f1)
        MINOR=$(echo "$VERSION" | cut -d. -f2)
        if [ "$MAJOR" -ge 3 ] && [ "$MINOR" -ge 9 ]; then
            PYTHON_CMD="$cmd"
            log_success "Python $VERSION ($cmd)"
            break
        fi
    fi
done

if [ -z "$PYTHON_CMD" ]; then
    log_warning "Python 3.9+ 없음. 설치합니다..."
    brew install python@3.11
    PYTHON_CMD="python3.11"
fi

# --------------------------------------------------------------
# 5. uv 설치 (pip 대체 - 의존성 해결 능력이 훨씬 강력)
# --------------------------------------------------------------
log_step "uv 패키지 매니저 확인"
if ! command -v uv &>/dev/null; then
    log_warning "uv 없음. 설치합니다..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    # uv 경로 등록
    export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
    source "$HOME/.local/bin/env" 2>/dev/null || true
fi

if ! command -v uv &>/dev/null; then
    log_error "uv 설치 후 터미널을 재시작하고 다시 실행해주세요."
    log_info "재실행 명령: source ~/.zshrc && ./setup.sh"
    exit 1
fi
log_success "uv $(uv --version)"

# --------------------------------------------------------------
# 6. 가상환경 (uv 사용)
# --------------------------------------------------------------
log_step "가상환경 설정"
if [ ! -d ".venv" ]; then
    uv venv .venv --python "$PYTHON_CMD"
    log_success "가상환경 생성"
fi
source .venv/bin/activate
log_success "가상환경 활성화"

# --------------------------------------------------------------
# 7. MetaGPT 설치 (uv 사용 - 복잡한 의존성 자동 해결)
# --------------------------------------------------------------
log_step "MetaGPT 설치 (uv 사용)"
log_info "의존성이 많아 수 분 소요될 수 있습니다..."

# setuptools 먼저 설치 (pkg_resources 제공)
uv pip install "setuptools>=68.0" --quiet

# MetaGPT 최신 안정 버전 명시 설치 (v0.1 구버전 방지)
uv pip install "metagpt>=0.8.0" python-dotenv

log_success "MetaGPT 설치 완료"

# --------------------------------------------------------------
# 7. API 키 수집 및 config 생성
# --------------------------------------------------------------
log_step "API 키 설정"

mkdir -p ~/.metagpt

if [ "$PROVIDER_CHOICE" = "1" ]; then
    PROVIDER="anthropic"
    MODEL="claude-opus-4-6"
    echo ""
    log_info "Anthropic API 키 (https://console.anthropic.com):"
    read -r -s API_KEY
    API_KEY="${API_KEY:-여기에_API_키_입력}"

    cat > ~/.metagpt/config2.yaml << EOF
llm:
  api_type: anthropic
  model: ${MODEL}
  api_key: ${API_KEY}
  max_token: 4096
EOF
else
    PROVIDER="openai"
    MODEL="gpt-4o"
    echo ""
    log_info "OpenAI API 키 (https://platform.openai.com):"
    read -r -s API_KEY
    API_KEY="${API_KEY:-여기에_API_키_입력}"

    cat > ~/.metagpt/config2.yaml << EOF
llm:
  api_type: openai
  model: ${MODEL}
  api_key: ${API_KEY}
  max_token: 4096
EOF
fi

log_success "~/.metagpt/config2.yaml 생성 ($PROVIDER / $MODEL)"

# .env 파일 (로컬 참고용)
cat > .env << EOF
PROVIDER=${PROVIDER}
MODEL=${MODEL}
EOF
echo ".env" > .gitignore
echo ".venv" >> .gitignore

# --------------------------------------------------------------
# 8. 예시 실행 스크립트 생성
# --------------------------------------------------------------
log_step "예시 파일 생성"

cat > run.sh << 'EOF'
#!/bin/bash
# MetaGPT 실행 스크립트
source .venv/bin/activate

echo ""
echo "======================================================"
echo "  MetaGPT - AI 소프트웨어 개발팀"
echo "======================================================"
echo "만들고 싶은 것을 입력하세요."
echo "예시: '할일 관리 웹앱', '날씨 알림 CLI 도구'"
echo ""
read -r -p "아이디어: " IDEA

if [ -z "$IDEA" ]; then
    echo "아이디어를 입력해주세요."
    exit 1
fi

echo ""
echo "프로젝트 시작: $IDEA"
echo "결과물 위치: workspace/"
echo ""

metagpt "$IDEA"
EOF
chmod +x run.sh
log_success "run.sh 생성"

# Git 초기화
if [ ! -d ".git" ]; then
    git init --quiet
    git add .gitignore run.sh .env
    git commit -m "Initial MetaGPT project setup" --quiet
    log_success "Git 초기화"
fi

# --------------------------------------------------------------
# 9. 완료
# --------------------------------------------------------------
echo ""
echo "======================================================"
log_success "MetaGPT 설치 완료!"
echo "======================================================"
echo ""
echo "  설정 파일: ~/.metagpt/config2.yaml"
echo "  프로젝트:  $(pwd)"
echo ""
echo "  실행 방법:"
echo "  1. ./run.sh                          # 대화형 실행"
echo "  2. metagpt '앱 아이디어를 입력하세요'  # 직접 실행"
echo ""
echo "  결과물은 workspace/ 폴더에 저장됩니다."
echo "======================================================"
echo ""
