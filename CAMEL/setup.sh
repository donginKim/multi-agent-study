#!/bin/bash

# ============================================================
# CAMEL AI 자동 설치 스크립트 (macOS 기준)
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
echo "   CAMEL AI 자동 설치 스크립트 (macOS)"
echo "======================================================"
echo ""

# --------------------------------------------------------------
# 1. 프로젝트 폴더
# --------------------------------------------------------------
log_step "프로젝트 설정"
log_info "프로젝트 이름 (기본값: my-camel-project):"
read -r PROJECT_NAME
PROJECT_NAME="${PROJECT_NAME:-my-camel-project}"

if [ -d "$PROJECT_NAME" ]; then
    log_warning "'$PROJECT_NAME' 이미 존재합니다. 계속할까요? (y/n):"
    read -r CONFIRM
    [ "$CONFIRM" != "y" ] && exit 0
else
    mkdir -p "$PROJECT_NAME"
fi
cd "$PROJECT_NAME"

# --------------------------------------------------------------
# 2. AI 프로바이더 선택
# --------------------------------------------------------------
log_step "AI 프로바이더 선택"
echo ""
echo "  [1] Anthropic (Claude) - 권장"
echo "  [2] OpenAI (GPT)"
echo ""
log_info "선택 (기본값: 1):"
read -r PROVIDER_CHOICE
PROVIDER_CHOICE="${PROVIDER_CHOICE:-1}"

if [ "$PROVIDER_CHOICE" = "2" ]; then
    PLATFORM="ModelPlatformType.OPENAI"
    MODEL_TYPE='"gpt-4o"'
    ENV_KEY="OPENAI_API_KEY"
    log_info "OpenAI API 키:"
else
    PLATFORM="ModelPlatformType.ANTHROPIC"
    MODEL_TYPE='"claude-opus-4-6"'
    ENV_KEY="ANTHROPIC_API_KEY"
    log_info "Anthropic API 키 (https://console.anthropic.com):"
fi
read -r -s API_KEY
API_KEY="${API_KEY:-여기에_API_키_입력}"

# --------------------------------------------------------------
# 3. Homebrew / Python 확인
# --------------------------------------------------------------
log_step "Homebrew 확인"
if ! command -v brew &>/dev/null; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
log_success "Homebrew OK"

log_step "Python 확인"
PYTHON_CMD=""
for cmd in python3.11 python3.10 python3; do
    if command -v "$cmd" &>/dev/null; then
        VERSION=$("$cmd" -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')")
        MAJOR=$(echo "$VERSION" | cut -d. -f1)
        MINOR=$(echo "$VERSION" | cut -d. -f2)
        if [ "$MAJOR" -ge 3 ] && [ "$MINOR" -ge 10 ]; then
            PYTHON_CMD="$cmd"
            log_success "Python $VERSION ($cmd)"
            break
        fi
    fi
done
if [ -z "$PYTHON_CMD" ]; then
    brew install python@3.11
    PYTHON_CMD="python3.11"
fi

# --------------------------------------------------------------
# 4. 가상환경 및 패키지 설치
# --------------------------------------------------------------
log_step "가상환경 설정"
if [ ! -d ".venv" ]; then
    "$PYTHON_CMD" -m venv .venv
fi
source .venv/bin/activate
pip install --upgrade pip --quiet
log_success "가상환경 활성화"

log_step "CAMEL 설치"
pip install 'camel-ai[web_tools]' python-dotenv --quiet
log_success "CAMEL 설치 완료"

# --------------------------------------------------------------
# 5. 환경 설정
# --------------------------------------------------------------
log_step "환경 설정"

cat > .env << EOF
${ENV_KEY}=${API_KEY}
EOF
echo ".env" > .gitignore
echo ".venv" >> .gitignore
log_success ".env 생성"

# --------------------------------------------------------------
# 6. 예시 파일 생성
# --------------------------------------------------------------
log_step "예시 파일 생성"

# 단일 에이전트 테스트
cat > test_agent.py << PYEOF
"""단일 에이전트 연결 테스트"""
from dotenv import load_dotenv
from camel.models import ModelFactory
from camel.types import ${PLATFORM%.*}
from camel.agents import ChatAgent
from camel.messages import BaseMessage

load_dotenv()

model = ModelFactory.create(
    model_platform=${PLATFORM},
    model_type=${MODEL_TYPE},
)

agent = ChatAgent(
    system_message=BaseMessage.make_assistant_message(
        role_name="Assistant",
        content="당신은 친절한 AI 어시스턴트입니다.",
    ),
    model=model,
)

response = agent.step(
    BaseMessage.make_user_message(
        role_name="User",
        content="'연결 성공!'이라고만 답해줘",
    )
)
print("[OK]", response.msgs[0].content)
PYEOF

# 역할극 메인 파일
cat > main.py << PYEOF
"""
CAMEL AI - 1인 사업가용 역할극 멀티 에이전트 시스템
기획자 ↔ 개발자가 대화하며 프로젝트를 완성합니다.
"""
from dotenv import load_dotenv
from camel.models import ModelFactory
from camel.types import ${PLATFORM%.*}
from camel.societies import RolePlaying
from camel.utils import print_text_animated

load_dotenv()

def run_project(task: str, max_turns: int = 15):
    model = ModelFactory.create(
        model_platform=${PLATFORM},
        model_type=${MODEL_TYPE},
    )

    session = RolePlaying(
        assistant_role_name="시니어 풀스택 개발자",
        user_role_name="제품 기획자",
        task_prompt=task,
        model=model,
        with_task_specify=True,  # 태스크를 더 구체화
    )

    print("\n" + "="*60)
    print("  CAMEL AI - 역할극 멀티 에이전트")
    print("="*60)
    print(f"  태스크: {task}")
    print("="*60 + "\n")

    user_response = None
    for turn in range(max_turns):
        assistant_response, user_response = session.step(user_response)

        print(f"\n--- Turn {turn + 1} ---")
        print(f"[기획자]: {user_response.msg.content}\n")
        print(f"[개발자]: {assistant_response.msg.content}\n")

        # 태스크 완료 감지
        if (
            "CAMEL_TASK_DONE" in assistant_response.msg.content
            or "CAMEL_TASK_DONE" in user_response.msg.content
        ):
            print("\n태스크 완료!")
            break

        user_response = user_response


if __name__ == "__main__":
    print("\n============================")
    print("  CAMEL AI 에이전트 시스템")
    print("============================")
    task = input("프로젝트 아이디어 입력: ").strip()
    if task:
        run_project(task)
PYEOF

log_success "test_agent.py / main.py 생성"

# Git 초기화
if [ ! -d ".git" ]; then
    git init --quiet
    git add .gitignore test_agent.py main.py
    git commit -m "Initial CAMEL project setup" --quiet
    log_success "Git 초기화"
fi

# --------------------------------------------------------------
# 7. 완료
# --------------------------------------------------------------
echo ""
echo "======================================================"
log_success "CAMEL AI 설치 완료!"
echo "======================================================"
echo ""
echo "  다음 단계:"
echo "  1. source .venv/bin/activate"
echo "  2. python test_agent.py   # 연결 테스트"
echo "  3. python main.py         # 역할극 실행"
echo ""
echo "  참고: https://docs.camel-ai.org/"
echo "======================================================"
echo ""
