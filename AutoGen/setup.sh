#!/bin/bash

# ============================================================
# AutoGen 멀티 AI 프로바이더 자동화 세팅 스크립트 (macOS 기준)
# 지원: Anthropic(Claude), OpenAI(GPT), Google(Gemini), Ollama(로컬)
# ============================================================

set -e

# 색상 정의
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
echo "   AutoGen 멀티 AI 프로바이더 세팅 (macOS)"
echo "======================================================"
echo ""

# --------------------------------------------------------------
# 1. 프로젝트 폴더 설정
# --------------------------------------------------------------
log_step "프로젝트 설정"
log_info "프로젝트 이름을 입력하세요 (기본값: my-agent-project):"
read -r PROJECT_NAME
PROJECT_NAME="${PROJECT_NAME:-my-agent-project}"

if [ -d "$PROJECT_NAME" ]; then
    log_warning "폴더 '$PROJECT_NAME' 이 이미 존재합니다. 계속할까요? (y/n):"
    read -r CONFIRM
    [ "$CONFIRM" != "y" ] && log_info "종료합니다." && exit 0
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
echo "  사용할 AI 프로바이더를 선택하세요 (여러 개 선택 가능):"
echo ""
echo "  [1] Anthropic  - Claude (claude-opus, claude-sonnet 등)"
echo "  [2] OpenAI     - GPT (gpt-4o, gpt-4o-mini 등)"
echo "  [3] Google     - Gemini (gemini-1.5-pro 등)"
echo "  [4] Ollama     - 로컬 모델 (llama3, mistral 등, 무료)"
echo ""
echo "  예시: '1 2' 또는 '1 4' 또는 '1 2 3 4'"
log_info "선택 (기본값: 1):"
read -r PROVIDER_INPUT
PROVIDER_INPUT="${PROVIDER_INPUT:-1}"

USE_ANTHROPIC=false
USE_OPENAI=false
USE_GOOGLE=false
USE_OLLAMA=false

for p in $PROVIDER_INPUT; do
    case $p in
        1) USE_ANTHROPIC=true ;;
        2) USE_OPENAI=true ;;
        3) USE_GOOGLE=true ;;
        4) USE_OLLAMA=true ;;
    esac
done

echo ""
log_success "선택된 프로바이더:"
$USE_ANTHROPIC && echo "    - Anthropic (Claude)"
$USE_OPENAI    && echo "    - OpenAI (GPT)"
$USE_GOOGLE    && echo "    - Google (Gemini)"
$USE_OLLAMA    && echo "    - Ollama (로컬)"

# --------------------------------------------------------------
# 3. Homebrew 확인
# --------------------------------------------------------------
log_step "Homebrew 확인"
if ! command -v brew &>/dev/null; then
    log_warning "Homebrew가 없습니다. 설치합니다..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    log_success "Homebrew 설치 완료"
else
    log_success "Homebrew: $(brew --version | head -1)"
fi

# --------------------------------------------------------------
# 4. Python 확인
# --------------------------------------------------------------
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
    log_warning "Python 3.10+ 없음. Python 3.11 설치 중..."
    brew install python@3.11
    PYTHON_CMD="python3.11"
    log_success "Python 3.11 설치 완료"
fi

# Ollama 선택 시 설치 확인
if $USE_OLLAMA; then
    log_step "Ollama 확인"
    if ! command -v ollama &>/dev/null; then
        log_warning "Ollama가 없습니다. 설치합니다..."
        brew install ollama
        log_success "Ollama 설치 완료"
        log_info "Ollama 서버 시작: ollama serve"
        log_info "모델 다운로드 예시: ollama pull llama3.2"
    else
        log_success "Ollama 이미 설치됨"
    fi
fi

# --------------------------------------------------------------
# 5. 가상환경 생성
# --------------------------------------------------------------
log_step "가상환경 설정"
if [ ! -d ".venv" ]; then
    "$PYTHON_CMD" -m venv .venv
    log_success "가상환경 생성 완료"
else
    log_warning ".venv 이미 존재합니다. 건너뜁니다."
fi

source .venv/bin/activate
pip install --upgrade pip --quiet
log_success "가상환경 활성화 및 pip 업그레이드"

# --------------------------------------------------------------
# 6. 패키지 설치
# --------------------------------------------------------------
log_step "AutoGen 패키지 설치"

# 기본 패키지 + 선택된 프로바이더 extra 조합
EXTRAS=""
$USE_ANTHROPIC && EXTRAS="${EXTRAS}anthropic,"
$USE_OPENAI    && EXTRAS="${EXTRAS}openai,"
$USE_GOOGLE    && EXTRAS="${EXTRAS}openai,"   # Gemini는 openai 호환 API 사용
$USE_OLLAMA    && EXTRAS="${EXTRAS}ollama,"
EXTRAS="${EXTRAS%,}"  # 마지막 콤마 제거

if [ -n "$EXTRAS" ]; then
    pip install -U autogen-agentchat "autogen-ext[${EXTRAS}]" python-dotenv --quiet
else
    pip install -U autogen-agentchat autogen-ext python-dotenv --quiet
fi

log_success "AutoGen 설치 완료 (extras: ${EXTRAS:-없음})"

python -c "import autogen_agentchat" 2>/dev/null \
    && log_success "패키지 임포트 확인" \
    || { log_error "패키지 임포트 실패"; exit 1; }

# --------------------------------------------------------------
# 7. API 키 수집
# --------------------------------------------------------------
log_step "API 키 설정"

ENV_CONTENT=""
DEFAULT_PROVIDER=""

if $USE_ANTHROPIC; then
    echo ""
    log_info "Anthropic API 키 (https://console.anthropic.com):"
    read -r -s ANTHROPIC_KEY
    ENV_CONTENT="${ENV_CONTENT}ANTHROPIC_API_KEY=${ANTHROPIC_KEY:-여기에_입력}\n"
    [ -z "$DEFAULT_PROVIDER" ] && DEFAULT_PROVIDER="anthropic"
fi

if $USE_OPENAI; then
    echo ""
    log_info "OpenAI API 키 (https://platform.openai.com):"
    read -r -s OPENAI_KEY
    ENV_CONTENT="${ENV_CONTENT}OPENAI_API_KEY=${OPENAI_KEY:-여기에_입력}\n"
    [ -z "$DEFAULT_PROVIDER" ] && DEFAULT_PROVIDER="openai"
fi

if $USE_GOOGLE; then
    echo ""
    log_info "Google AI API 키 (https://aistudio.google.com):"
    read -r -s GOOGLE_KEY
    ENV_CONTENT="${ENV_CONTENT}GOOGLE_API_KEY=${GOOGLE_KEY:-여기에_입력}\n"
    [ -z "$DEFAULT_PROVIDER" ] && DEFAULT_PROVIDER="google"
fi

if $USE_OLLAMA; then
    ENV_CONTENT="${ENV_CONTENT}OLLAMA_BASE_URL=http://localhost:11434\n"
    [ -z "$DEFAULT_PROVIDER" ] && DEFAULT_PROVIDER="ollama"
fi

printf "${ENV_CONTENT}" > .env
log_success ".env 파일 생성 완료"

# .gitignore
[ ! -f ".gitignore" ] && touch .gitignore
grep -q "^\.env$" .gitignore 2>/dev/null || echo ".env" >> .gitignore
grep -q "^\.venv$" .gitignore 2>/dev/null || echo ".venv" >> .gitignore
log_success ".gitignore 업데이트"

# --------------------------------------------------------------
# 8. 프로젝트 파일 생성
# --------------------------------------------------------------
log_step "프로젝트 파일 생성"

mkdir -p agents tools output

# requirements.txt
REQ_EXTRAS="$EXTRAS"
cat > requirements.txt << EOF
autogen-agentchat>=0.4.0
autogen-ext[${REQ_EXTRAS:-anthropic}]>=0.4.0
python-dotenv>=1.0.0
EOF
log_success "requirements.txt 생성"

# ------- model_factory.py -------
cat > model_factory.py << 'PYEOF'
"""
멀티 AI 프로바이더 팩토리
지원: Anthropic(Claude), OpenAI(GPT), Google(Gemini), Ollama(로컬)
"""
import os
from typing import Any


def create_client(provider: str, model: str) -> Any:
    """프로바이더와 모델명으로 AutoGen 호환 클라이언트를 반환합니다."""
    provider = provider.lower()

    if provider == "anthropic":
        from autogen_ext.models.anthropic import AnthropicChatCompletionClient
        return AnthropicChatCompletionClient(model=model)

    elif provider == "openai":
        from autogen_ext.models.openai import OpenAIChatCompletionClient
        return OpenAIChatCompletionClient(model=model)

    elif provider == "google":
        # Gemini는 OpenAI 호환 API로 연결
        from autogen_ext.models.openai import OpenAIChatCompletionClient
        return OpenAIChatCompletionClient(
            model=model,
            base_url="https://generativelanguage.googleapis.com/v1beta/openai/",
            api_key=os.getenv("GOOGLE_API_KEY", ""),
        )

    elif provider == "ollama":
        from autogen_ext.models.ollama import OllamaChatCompletionClient
        return OllamaChatCompletionClient(
            model=model,
            host=os.getenv("OLLAMA_BASE_URL", "http://localhost:11434"),
        )

    else:
        raise ValueError(f"지원하지 않는 프로바이더: {provider}\n지원 목록: anthropic, openai, google, ollama")
PYEOF
log_success "model_factory.py 생성"

# ------- config.py (에이전트별 모델 설정) -------
# 선택된 프로바이더에 따라 기본값 결정
PLANNER_PROVIDER="$DEFAULT_PROVIDER"
DEVELOPER_PROVIDER="$DEFAULT_PROVIDER"
REVIEWER_PROVIDER="$DEFAULT_PROVIDER"

get_default_model() {
    case $1 in
        anthropic) echo "claude-opus-4-6" ;;
        openai)    echo "gpt-4o" ;;
        google)    echo "gemini-1.5-pro" ;;
        ollama)    echo "llama3.2" ;;
        *)         echo "claude-sonnet-4-6" ;;
    esac
}

PLANNER_MODEL=$(get_default_model "$PLANNER_PROVIDER")
DEVELOPER_MODEL=$(get_default_model "$DEVELOPER_PROVIDER")
REVIEWER_MODEL=$(get_default_model "$REVIEWER_PROVIDER")

# 비용 절약: 개발자는 더 저렴한 모델 사용
if [ "$DEVELOPER_PROVIDER" = "anthropic" ]; then
    DEVELOPER_MODEL="claude-sonnet-4-6"
elif [ "$DEVELOPER_PROVIDER" = "openai" ]; then
    DEVELOPER_MODEL="gpt-4o-mini"
fi

cat > config.py << PYEOF
"""
에이전트별 AI 모델 설정
provider: anthropic | openai | google | ollama
model: 각 프로바이더의 모델명
"""

AGENT_CONFIG = {
    "planner": {
        "provider": "${PLANNER_PROVIDER}",
        "model":    "${PLANNER_MODEL}",
    },
    "developer": {
        "provider": "${DEVELOPER_PROVIDER}",
        "model":    "${DEVELOPER_MODEL}",
    },
    "reviewer": {
        "provider": "${REVIEWER_PROVIDER}",
        "model":    "${REVIEWER_MODEL}",
    },
}

# 사용 가능한 모델 참고
# Anthropic : claude-opus-4-6, claude-sonnet-4-6, claude-haiku-4-5-20251001
# OpenAI    : gpt-4o, gpt-4o-mini, o1-preview
# Google    : gemini-1.5-pro, gemini-1.5-flash, gemini-2.0-flash
# Ollama    : llama3.2, mistral, qwen2.5-coder (ollama pull <모델명>)
PYEOF
log_success "config.py 생성"

# ------- main.py -------
cat > main.py << 'PYEOF'
"""
1인 사업가용 멀티 에이전트 시스템
멀티 AI 프로바이더 지원 (Anthropic, OpenAI, Google, Ollama)
"""
import asyncio
from dotenv import load_dotenv
from autogen_agentchat.agents import AssistantAgent
from autogen_agentchat.teams import RoundRobinGroupChat
from autogen_agentchat.conditions import TextMentionTermination
from autogen_agentchat.ui import Console
from config import AGENT_CONFIG
from model_factory import create_client

load_dotenv()


async def main():
    # config.py 기반으로 클라이언트 생성
    planner_client  = create_client(**AGENT_CONFIG["planner"])
    dev_client      = create_client(**AGENT_CONFIG["developer"])
    reviewer_client = create_client(**AGENT_CONFIG["reviewer"])

    print("\n에이전트 구성:")
    for name, cfg in AGENT_CONFIG.items():
        print(f"  {name:10s}: {cfg['provider']:10s} / {cfg['model']}")

    # 기획자
    planner = AssistantAgent(
        name="planner",
        model_client=planner_client,
        system_message="""
        당신은 제품 기획 전문가입니다.
        사용자의 아이디어를 받아 PRD(제품 요구사항 문서)를 작성하세요:
        - 핵심 기능 목록 (우선순위 포함)
        - 타겟 사용자
        - 성공 지표
        완료 후 'PLAN_DONE'을 출력하세요.
        """,
    )

    # 개발자
    developer = AssistantAgent(
        name="developer",
        model_client=dev_client,
        system_message="""
        당신은 시니어 풀스택 개발자입니다.
        기획자의 PRD를 받아 기술 구현 계획을 작성하세요:
        - 기술 스택 선정 및 이유
        - 주요 컴포넌트 구조
        - 핵심 코드 예시
        완료 후 'CODE_DONE'을 출력하세요.
        """,
    )

    # 검토자
    reviewer = AssistantAgent(
        name="reviewer",
        model_client=reviewer_client,
        system_message="""
        당신은 시니어 테크 리드입니다.
        기획과 구현 계획을 검토하세요:
        - 실현 가능성 평가
        - 누락된 요소 지적
        - 개선 제안
        문제 없으면 반드시 'APPROVE'를 출력하세요.
        """,
    )

    termination = TextMentionTermination("APPROVE")
    team = RoundRobinGroupChat(
        participants=[planner, developer, reviewer],
        termination_condition=termination,
        max_turns=9,
    )

    print("\n" + "="*60)
    print("  1인 사업가 멀티 에이전트 시스템")
    print("="*60)
    idea = input("아이디어 입력 (종료: Ctrl+C): ").strip()
    if not idea:
        return

    print("\n" + "="*60 + "\n")
    await Console(team.run_stream(task=idea))

    await planner_client.close()
    await dev_client.close()
    await reviewer_client.close()


if __name__ == "__main__":
    asyncio.run(main())
PYEOF
log_success "main.py 생성"

# ------- test_connection.py -------
cat > test_connection.py << 'PYEOF'
"""멀티 프로바이더 연결 테스트"""
import asyncio
from dotenv import load_dotenv
from autogen_core.models import UserMessage
from config import AGENT_CONFIG
from model_factory import create_client

load_dotenv()

async def test():
    print("\n연결 테스트 시작...\n")
    tested = set()

    for agent_name, cfg in AGENT_CONFIG.items():
        key = (cfg["provider"], cfg["model"])
        if key in tested:
            continue
        tested.add(key)

        print(f"  [{cfg['provider']}] {cfg['model']} 테스트 중...", end=" ", flush=True)
        try:
            client = create_client(**cfg)
            result = await client.create([
                UserMessage(content="'OK'라고만 답해주세요.", source="user")
            ])
            print(f"OK - {result.content.strip()[:30]}")
            await client.close()
        except Exception as e:
            print(f"실패 - {e}")

    print("\n테스트 완료.")

asyncio.run(test())
PYEOF
log_success "test_connection.py 생성"

# --------------------------------------------------------------
# 9. Git 초기화
# --------------------------------------------------------------
if [ ! -d ".git" ]; then
    git init --quiet
    git add requirements.txt .gitignore main.py model_factory.py config.py test_connection.py
    git commit -m "Initial AutoGen multi-provider project setup" --quiet
    log_success "Git 초기화 완료"
fi

# --------------------------------------------------------------
# 10. 완료 메시지
# --------------------------------------------------------------
echo ""
echo "======================================================"
log_success "세팅 완료!"
echo "======================================================"
echo ""
echo "  프로젝트 위치: $(pwd)"
echo ""
echo "  에이전트 구성 변경: config.py 파일을 수정하세요"
echo ""
echo "  다음 단계:"
echo "  1. source .venv/bin/activate"
echo "  2. python test_connection.py   # 연결 테스트"
echo "  3. python main.py              # 에이전트 실행"
echo ""
if $USE_OLLAMA; then
    echo "  Ollama 사용 전 필요:"
    echo "  $ ollama serve             # 서버 시작 (별도 터미널)"
    echo "  $ ollama pull llama3.2     # 모델 다운로드"
    echo ""
fi
echo "  참고: https://microsoft.github.io/autogen/stable/"
echo "======================================================"
echo ""
