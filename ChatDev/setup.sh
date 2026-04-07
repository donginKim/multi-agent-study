#!/bin/bash

# ============================================================
# ChatDev 자동 설치 스크립트 (macOS 기준)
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
echo "   ChatDev 자동 설치 스크립트 (macOS)"
echo "======================================================"
echo ""

# --------------------------------------------------------------
# 1. 설치 방법 선택
# --------------------------------------------------------------
log_step "설치 방법 선택"
echo ""
echo "  [1] 웹 UI 버전 (ChatDev 2.x) - 브라우저에서 사용, Node.js 필요"
echo "  [2] Docker 버전              - 가장 간단, Docker 필요"
echo "  [3] Python SDK만             - CLI 방식, 가장 가벼움"
echo ""
log_info "선택 (기본값: 1):"
read -r INSTALL_METHOD
INSTALL_METHOD="${INSTALL_METHOD:-1}"

# --------------------------------------------------------------
# 2. AI 프로바이더 선택
# --------------------------------------------------------------
log_step "AI 프로바이더 선택"
echo ""
echo "  [1] OpenAI (GPT-4o)      - 기본 권장"
echo "  [2] Anthropic (Claude)   - claude-opus-4-6"
echo ""
log_info "선택 (기본값: 1):"
read -r PROVIDER_CHOICE
PROVIDER_CHOICE="${PROVIDER_CHOICE:-1}"

if [ "$PROVIDER_CHOICE" = "2" ]; then
    PROVIDER="anthropic"
    BASE_URL="https://api.anthropic.com/v1"
    log_info "Anthropic API 키 (https://console.anthropic.com):"
else
    PROVIDER="openai"
    BASE_URL="https://api.openai.com/v1"
    log_info "OpenAI API 키 (https://platform.openai.com):"
fi
read -r -s API_KEY
API_KEY="${API_KEY:-여기에_API_키_입력}"

# --------------------------------------------------------------
# 3. Homebrew 확인
# --------------------------------------------------------------
log_step "Homebrew 확인"
if ! command -v brew &>/dev/null; then
    log_warning "Homebrew 없음. 설치합니다..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
log_success "Homebrew OK"

# --------------------------------------------------------------
# 방법 1: 웹 UI 버전
# --------------------------------------------------------------
if [ "$INSTALL_METHOD" = "1" ]; then
    log_step "Node.js 확인"
    if ! command -v node &>/dev/null; then
        log_warning "Node.js 없음. 설치합니다..."
        brew install node
    fi
    NODE_VER=$(node --version | sed 's/v//' | cut -d. -f1)
    if [ "$NODE_VER" -lt 18 ]; then
        log_warning "Node.js 18 이상 필요. 업그레이드합니다..."
        brew upgrade node
    fi
    log_success "Node.js $(node --version)"

    log_step "uv 설치 확인"
    if ! command -v uv &>/dev/null; then
        log_warning "uv 없음. 설치합니다..."
        curl -LsSf https://astral.sh/uv/install.sh | sh
        export PATH="$HOME/.cargo/bin:$PATH"
    fi
    log_success "uv OK"

    log_step "ChatDev 저장소 클론"
    if [ -d "ChatDev" ]; then
        log_warning "ChatDev 폴더 이미 존재. 업데이트합니다..."
        cd ChatDev && git pull --quiet && cd ..
    else
        git clone https://github.com/OpenBMB/ChatDev.git --quiet
        log_success "ChatDev 클론 완료"
    fi
    cd ChatDev

    log_step "Python 백엔드 설치"
    uv sync --quiet
    log_success "백엔드 설치 완료"

    log_step "Node.js 프론트엔드 설치"
    cd frontend && npm install --silent && cd ..
    log_success "프론트엔드 설치 완료"

    log_step "환경 변수 설정"
    if [ -f ".env.example" ]; then
        cp .env.example .env
    else
        touch .env
    fi

    cat > .env << EOF
API_KEY=${API_KEY}
BASE_URL=${BASE_URL}
EOF
    log_success ".env 설정 완료"

    cat > ../run.sh << 'EOF'
#!/bin/bash
cd ChatDev
echo "ChatDev 시작 중..."
echo "브라우저에서 http://localhost:5173 접속하세요"
make dev
EOF
    chmod +x ../run.sh

# --------------------------------------------------------------
# 방법 2: Docker 버전
# --------------------------------------------------------------
elif [ "$INSTALL_METHOD" = "2" ]; then
    log_step "Docker 확인"
    if ! command -v docker &>/dev/null; then
        log_error "Docker가 설치되어 있지 않습니다."
        log_info "https://docs.docker.com/desktop/install/mac-install/ 에서 설치 후 재실행하세요."
        exit 1
    fi
    log_success "Docker OK"

    log_step "ChatDev 저장소 클론"
    if [ ! -d "ChatDev" ]; then
        git clone https://github.com/OpenBMB/ChatDev.git --quiet
        log_success "ChatDev 클론 완료"
    fi
    cd ChatDev

    log_step "환경 변수 설정"
    [ -f ".env.example" ] && cp .env.example .env || touch .env
    cat > .env << EOF
API_KEY=${API_KEY}
BASE_URL=${BASE_URL}
EOF
    log_success ".env 설정 완료"

    cat > ../run.sh << 'EOF'
#!/bin/bash
cd ChatDev
echo "ChatDev Docker 시작 중..."
docker compose up --build
EOF
    chmod +x ../run.sh

# --------------------------------------------------------------
# 방법 3: Python SDK
# --------------------------------------------------------------
elif [ "$INSTALL_METHOD" = "3" ]; then
    log_step "Python 확인"
    PYTHON_CMD=""
    for cmd in python3.12 python3.11 python3; do
        if command -v "$cmd" &>/dev/null; then
            VERSION=$("$cmd" -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
            MAJOR=$(echo "$VERSION" | cut -d. -f1)
            MINOR=$(echo "$VERSION" | cut -d. -f2)
            if [ "$MAJOR" -ge 3 ] && [ "$MINOR" -ge 11 ]; then
                PYTHON_CMD="$cmd"
                break
            fi
        fi
    done
    [ -z "$PYTHON_CMD" ] && brew install python@3.12 && PYTHON_CMD="python3.12"
    log_success "Python OK"

    "$PYTHON_CMD" -m venv .venv
    source .venv/bin/activate
    pip install chatdev python-dotenv --quiet
    log_success "chatdev SDK 설치 완료"

    cat > .env << EOF
API_KEY=${API_KEY}
BASE_URL=${BASE_URL}
EOF

    cat > run.py << 'EOF'
"""ChatDev Python SDK 실행"""
import os
from dotenv import load_dotenv
load_dotenv()

os.environ["OPENAI_API_KEY"] = os.getenv("API_KEY", "")

from chatdev import ChatChain

print("\n============================")
print("  ChatDev - AI 개발팀")
print("============================")
task = input("만들고 싶은 것: ").strip()
name = input("프로젝트 이름 (영문): ").strip() or "MyProject"

chain = ChatChain(task=task, project_name=name)
chain.run()
EOF

    cat > run.sh << 'EOF'
#!/bin/bash
source .venv/bin/activate
python run.py
EOF
    chmod +x run.sh
fi

# --------------------------------------------------------------
# 완료
# --------------------------------------------------------------
echo ""
echo "======================================================"
log_success "ChatDev 설치 완료!"
echo "======================================================"
echo ""
if [ "$INSTALL_METHOD" = "1" ] || [ "$INSTALL_METHOD" = "2" ]; then
    echo "  실행: ./run.sh"
    echo "  접속: http://localhost:5173"
else
    echo "  실행: ./run.sh"
fi
echo ""
echo "  참고: https://github.com/OpenBMB/ChatDev"
echo "======================================================"
echo ""
