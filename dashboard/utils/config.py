"""전역 설정 관리"""
import json
from pathlib import Path

BASE_DIR      = Path(__file__).parent.parent
SETTINGS_PATH = BASE_DIR / "settings.json"

PROVIDER_META = {
    "anthropic": {
        "label": "Anthropic (Claude)",
        "icon": "🟠",
        "models": ["claude-opus-4-6", "claude-sonnet-4-6", "claude-haiku-4-5-20251001"],
        "key_link": "https://console.anthropic.com",
    },
    "openai": {
        "label": "OpenAI (GPT)",
        "icon": "🟢",
        "models": ["gpt-4o", "gpt-4o-mini", "o1-preview"],
        "key_link": "https://platform.openai.com",
    },
    "google": {
        "label": "Google (Gemini)",
        "icon": "🔵",
        "models": ["gemini-1.5-pro", "gemini-1.5-flash", "gemini-2.0-flash"],
        "key_link": "https://aistudio.google.com",
    },
    "ollama": {
        "label": "Ollama (로컬)",
        "icon": "⚫",
        "models": ["llama3.2", "mistral", "qwen2.5-coder"],
        "key_link": "",
    },
}

DEFAULT = {
    "providers": {
        "anthropic": {"api_key": "", "model": "claude-opus-4-6",  "enabled": False},
        "openai":    {"api_key": "", "model": "gpt-4o",           "enabled": False},
        "google":    {"api_key": "", "model": "gemini-1.5-pro",   "enabled": False},
        "ollama":    {"api_key": "", "model": "llama3.2",         "enabled": False,
                      "base_url": "http://localhost:11434"},
    },
    "frameworks": {
        "autogen": {
            "active_provider": "anthropic",
            "agents": [
                {"id": "planner",   "name": "기획자",  "icon": "🗂",  "enabled": True,  "deletable": False,
                 "description": "요구사항을 분석하고 PRD를 작성합니다."},
                {"id": "developer", "name": "개발자",  "icon": "💻",  "enabled": True,  "deletable": False,
                 "description": "실제 코드를 구현합니다."},
                {"id": "reviewer",  "name": "검토자",  "icon": "🔍",  "enabled": True,  "deletable": False,
                 "description": "코드를 리뷰하고 피드백합니다."},
            ],
        },
        "metagpt": {
            "active_provider": "anthropic",
            "agents": [
                {"id": "product_manager", "name": "기획자",          "icon": "🗂",  "role_class": "ProductManager", "enabled": True,  "deletable": False,
                 "description": "아이디어를 분석하고 PRD를 작성합니다."},
                {"id": "architect",       "name": "아키텍트",        "icon": "🏗",  "role_class": "Architect",      "enabled": True,  "deletable": False,
                 "description": "시스템 구조와 API를 설계합니다."},
                {"id": "engineer",        "name": "개발자",          "icon": "💻",  "role_class": "Engineer",       "enabled": True,  "deletable": False,
                 "description": "설계서를 바탕으로 코드를 구현합니다."},
                {"id": "qa_engineer",     "name": "검토자",          "icon": "🔍",  "role_class": "QaEngineer",     "enabled": True,  "deletable": False,
                 "description": "코드를 리뷰하고 테스트를 작성합니다."},
                {"id": "project_manager", "name": "프로젝트 매니저", "icon": "📋",  "role_class": "ProjectManager", "enabled": False, "deletable": False,
                 "description": "태스크를 분배하고 일정을 관리합니다."},
            ],
        },
        "chatdev": {
            "active_provider": "openai",
            "agents": [
                {"id": "ceo",       "name": "CEO",       "icon": "👔", "enabled": True,  "deletable": False, "description": "프로젝트 방향을 결정합니다."},
                {"id": "cto",       "name": "CTO",       "icon": "🔧", "enabled": True,  "deletable": False, "description": "기술 스택을 결정합니다."},
                {"id": "developer", "name": "개발자",    "icon": "💻", "enabled": True,  "deletable": False, "description": "코드를 구현합니다."},
                {"id": "tester",    "name": "테스터",    "icon": "🧪", "enabled": True,  "deletable": False, "description": "버그를 찾고 테스트합니다."},
            ],
        },
        "camel": {
            "active_provider": "anthropic",
            "agents": [
                {"id": "assistant", "name": "어시스턴트", "icon": "🤖", "enabled": True,  "deletable": False, "description": "태스크를 실행하는 역할입니다."},
                {"id": "user",      "name": "유저 역할",  "icon": "👤", "enabled": True,  "deletable": False, "description": "지시를 내리는 역할입니다."},
            ],
        },
    },
    "stats": {
        "autogen": {"projects": 0},
        "metagpt": {"projects": 0},
        "chatdev": {"projects": 0},
        "camel":   {"projects": 0},
    },
}


def load() -> dict:
    if SETTINGS_PATH.exists():
        try:
            data = json.loads(SETTINGS_PATH.read_text(encoding="utf-8"))
            for k, v in DEFAULT.items():
                if k not in data:
                    data[k] = v
            return data
        except Exception:
            pass
    return json.loads(json.dumps(DEFAULT))  # deep copy


def save(settings: dict):
    SETTINGS_PATH.write_text(
        json.dumps(settings, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )


def output_dir(framework: str) -> Path:
    d = BASE_DIR / "output" / framework
    d.mkdir(parents=True, exist_ok=True)
    return d
