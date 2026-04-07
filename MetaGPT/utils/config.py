"""
전역 설정 관리
settings.json 파일로 모든 설정을 저장/불러오기
"""
import json
from pathlib import Path

SETTINGS_PATH = Path(__file__).parent.parent / "settings.json"

DEFAULT_SETTINGS = {
    "active_provider": "anthropic",
    "providers": {
        "anthropic": {
            "api_key": "",
            "model": "claude-opus-4-6",
            "enabled": True,
            "models": ["claude-opus-4-6", "claude-sonnet-4-6", "claude-haiku-4-5-20251001"],
        },
        "openai": {
            "api_key": "",
            "model": "gpt-4o",
            "enabled": False,
            "models": ["gpt-4o", "gpt-4o-mini", "o1-preview"],
        },
        "google": {
            "api_key": "",
            "model": "gemini-1.5-pro",
            "enabled": False,
            "models": ["gemini-1.5-pro", "gemini-1.5-flash", "gemini-2.0-flash"],
        },
        "ollama": {
            "api_key": "",
            "model": "llama3.2",
            "base_url": "http://localhost:11434",
            "enabled": False,
            "models": ["llama3.2", "mistral", "qwen2.5-coder"],
        },
    },
    "agents": [
        {"id": "product_manager", "name": "기획자",        "icon": "🗂",  "role_class": "ProductManager", "enabled": True,  "deletable": False, "description": "아이디어를 분석하고 요구사항 문서를 작성합니다."},
        {"id": "architect",       "name": "아키텍트",      "icon": "🏗",  "role_class": "Architect",      "enabled": True,  "deletable": False, "description": "시스템 구조와 API를 설계합니다."},
        {"id": "engineer",        "name": "개발자",        "icon": "💻",  "role_class": "Engineer",       "enabled": True,  "deletable": False, "description": "설계서를 바탕으로 실제 코드를 구현합니다."},
        {"id": "qa_engineer",     "name": "검토자",        "icon": "🔍",  "role_class": "QaEngineer",     "enabled": True,  "deletable": False, "description": "코드를 리뷰하고 테스트 코드를 작성합니다."},
        {"id": "project_manager", "name": "프로젝트 매니저", "icon": "📋", "role_class": "ProjectManager", "enabled": False, "deletable": False, "description": "태스크를 분배하고 일정을 관리합니다."},
    ],
    "run": {
        "max_cost":  10.0,
        "n_rounds":  5,
        "n_workers": 1,
    },
    "stats": {
        "total_projects": 0,
        "total_tokens":   0,
    },
}


def load() -> dict:
    if SETTINGS_PATH.exists():
        try:
            data = json.loads(SETTINGS_PATH.read_text(encoding="utf-8"))
            # 새 키 병합 (업데이트 시 누락 방지)
            for k, v in DEFAULT_SETTINGS.items():
                if k not in data:
                    data[k] = v
            return data
        except Exception:
            pass
    return DEFAULT_SETTINGS.copy()


def save(settings: dict):
    SETTINGS_PATH.write_text(
        json.dumps(settings, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )


def get_active_provider(settings: dict) -> dict:
    key = settings.get("active_provider", "anthropic")
    return settings["providers"].get(key, {})


def write_metagpt_config(settings: dict):
    """MetaGPT의 config2.yaml 동기화"""
    try:
        import yaml
        provider_key = settings.get("active_provider", "anthropic")
        provider     = settings["providers"][provider_key]
        cfg_path     = Path.home() / ".metagpt" / "config2.yaml"
        cfg_path.parent.mkdir(exist_ok=True)
        cfg_path.write_text(
            yaml.dump({
                "llm": {
                    "api_type": provider_key,
                    "model":    provider["model"],
                    "api_key":  provider["api_key"],
                    "base_url": provider.get("base_url", ""),
                    "max_token": 4096,
                }
            }, allow_unicode=True)
        )
    except Exception:
        pass
