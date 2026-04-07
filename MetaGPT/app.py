"""
MetaGPT 대시보드
탭: AI 설정 / 에이전트 설정 / 실행 / 결과물
에이전트별 개별 모델/프로바이더 설정 지원
"""
import asyncio
import json
import zipfile
from datetime import datetime
from io import BytesIO
from pathlib import Path

import streamlit as st

BASE_DIR      = Path(__file__).parent
OUTPUT_DIR    = BASE_DIR / "output"
SETTINGS_PATH = BASE_DIR / "settings.json"
OUTPUT_DIR.mkdir(exist_ok=True)

PROVIDER_META = {
    "anthropic": {"label": "Anthropic",      "icon": "🟠", "models": ["claude-opus-4-6", "claude-sonnet-4-6", "claude-haiku-4-5-20251001"]},
    "openai":    {"label": "OpenAI",          "icon": "🟢", "models": ["gpt-4o", "gpt-4o-mini", "o1-preview"]},
    "google":    {"label": "Google (Gemini)", "icon": "🔵", "models": ["gemini-1.5-pro", "gemini-1.5-flash", "gemini-2.0-flash"]},
    "ollama":    {"label": "Ollama (로컬)",  "icon": "⚫", "models": ["llama3.2", "mistral", "qwen2.5-coder"]},
}

DEFAULT_SETTINGS = {
    "providers": {
        "anthropic": {"api_key": "", "base_url": ""},
        "openai":    {"api_key": "", "base_url": ""},
        "google":    {"api_key": "", "base_url": ""},
        "ollama":    {"api_key": "", "base_url": "http://localhost:11434"},
    },
    "agents": [
        {"id": "product_manager", "name": "기획자",          "icon": "🗂",  "role_class": "ProductManager",
         "enabled": True,  "deletable": False,
         "provider": "anthropic", "model": "claude-opus-4-6",
         "description": "아이디어를 분석하고 PRD를 작성합니다."},
        {"id": "architect",       "name": "아키텍트",        "icon": "🏗",  "role_class": "Architect",
         "enabled": True,  "deletable": False,
         "provider": "anthropic", "model": "claude-opus-4-6",
         "description": "시스템 구조와 API를 설계합니다."},
        {"id": "engineer",        "name": "개발자",          "icon": "💻",  "role_class": "Engineer",
         "enabled": True,  "deletable": False,
         "provider": "anthropic", "model": "claude-sonnet-4-6",
         "description": "설계서를 바탕으로 코드를 구현합니다."},
        {"id": "qa_engineer",     "name": "검토자",          "icon": "🔍",  "role_class": "QaEngineer",
         "enabled": True,  "deletable": False,
         "provider": "anthropic", "model": "claude-sonnet-4-6",
         "description": "코드를 리뷰하고 테스트를 작성합니다."},
        {"id": "project_manager", "name": "프로젝트 매니저", "icon": "📋",  "role_class": "ProjectManager",
         "enabled": False, "deletable": False,
         "provider": "anthropic", "model": "claude-haiku-4-5-20251001",
         "description": "태스크를 분배하고 일정을 관리합니다."},
    ],
    "run": {"max_cost": 10.0, "n_rounds": 5},
    "stats": {"projects": 0},
}

def load_settings():
    if SETTINGS_PATH.exists():
        try:
            return json.loads(SETTINGS_PATH.read_text(encoding="utf-8"))
        except Exception:
            pass
    return json.loads(json.dumps(DEFAULT_SETTINGS))

def save_settings(s):
    SETTINGS_PATH.write_text(json.dumps(s, ensure_ascii=False, indent=2), encoding="utf-8")

def sync_metagpt_config(active_provider: str, api_key: str, model: str):
    """MetaGPT 전역 설정 파일 동기화 (첫 번째 활성 에이전트 기준)"""
    try:
        import yaml
        path = Path.home() / ".metagpt" / "config2.yaml"
        path.parent.mkdir(exist_ok=True)
        path.write_text(
            yaml.dump({"llm": {"api_type": active_provider, "model": model,
                                "api_key": api_key, "max_token": 4096}},
                      allow_unicode=True)
        )
    except Exception:
        pass


# ── 앱 설정 ───────────────────────────────────────────────────
st.set_page_config(page_title="MetaGPT 대시보드", page_icon="🏢", layout="wide")

if "settings" not in st.session_state:
    st.session_state.settings = load_settings()
cfg = st.session_state.settings

st.title("🏢 MetaGPT 대시보드")

active_agents = [a for a in cfg["agents"] if a["enabled"]]
col1, col2, col3 = st.columns(3)
col1.metric("활성 에이전트", f"{len(active_agents)}개")
col2.metric("완료 프로젝트", f"{cfg['stats']['projects']}개")
if active_agents:
    summary = " → ".join(f"{a['icon']}{PROVIDER_META[a['provider']]['icon']}" for a in active_agents)
    col3.metric("에이전트 흐름", summary)
st.divider()

tab1, tab2, tab3, tab4 = st.tabs(["⚙️ AI 설정", "🤖 에이전트 설정", "🚀 실행", "📁 결과물"])


# ════════════════════════════════════════════════════════════
# TAB 1: AI 설정 (API 키 관리)
# ════════════════════════════════════════════════════════════
with tab1:
    st.subheader("⚙️ AI 프로바이더 API 키 설정")
    st.caption("각 프로바이더의 API 키를 등록하세요. 에이전트별 모델은 에이전트 설정에서 선택합니다.")

    for pid, pmeta in PROVIDER_META.items():
        pdata = cfg["providers"][pid]
        with st.container(border=True):
            c1, c2 = st.columns([1, 4])
            with c1:
                st.markdown(f"## {pmeta['icon']}")
                st.markdown(f"**{pmeta['label']}**")
            with c2:
                if pid == "ollama":
                    base_url = st.text_input("Base URL", value=pdata.get("base_url", "http://localhost:11434"), key=f"url_{pid}")
                    cfg["providers"][pid]["base_url"] = base_url
                    st.caption("Ollama는 API 키 없이 로컬에서 무료로 실행됩니다.")
                else:
                    link_map = {"anthropic": "https://console.anthropic.com", "openai": "https://platform.openai.com", "google": "https://aistudio.google.com"}
                    api_key = st.text_input(
                        "API 키", value=pdata["api_key"], type="password",
                        key=f"key_{pid}", placeholder="키를 입력하세요",
                        help=f"발급: {link_map.get(pid, '')}"
                    )
                    cfg["providers"][pid]["api_key"] = api_key
                    st.caption("✅ 등록됨" if pdata["api_key"] else "❌ 미등록")

    if st.button("💾 API 키 저장", type="primary"):
        save_settings(cfg)
        st.success("저장됐습니다!")


# ════════════════════════════════════════════════════════════
# TAB 2: 에이전트 설정 (에이전트별 모델 선택)
# ════════════════════════════════════════════════════════════
with tab2:
    st.subheader("🤖 에이전트 설정")
    st.caption("각 에이전트마다 다른 프로바이더와 모델을 선택할 수 있습니다.")

    for i, agent in enumerate(cfg["agents"]):
        with st.container(border=True):
            h1, h2 = st.columns([1, 11])
            with h1:
                en = st.toggle("", value=agent["enabled"], key=f"en_{agent['id']}")
                cfg["agents"][i]["enabled"] = en
            with h2:
                alpha = "1.0" if en else "0.4"
                st.markdown(
                    f"<div style='opacity:{alpha}'><b style='font-size:16px'>{agent['icon']} {agent['name']}</b>"
                    f"&nbsp;&nbsp;<small style='color:gray'>{agent['description']}</small></div>",
                    unsafe_allow_html=True,
                )

            if en:
                c1, c2, c3 = st.columns([3, 4, 1])
                with c1:
                    provider_options = list(PROVIDER_META.keys())
                    cur_provider = agent.get("provider", "anthropic")
                    sel_provider = st.selectbox(
                        "프로바이더", provider_options,
                        index=provider_options.index(cur_provider) if cur_provider in provider_options else 0,
                        key=f"prov_{agent['id']}",
                        format_func=lambda x: f"{PROVIDER_META[x]['icon']} {PROVIDER_META[x]['label']}",
                    )
                    cfg["agents"][i]["provider"] = sel_provider
                with c2:
                    models = PROVIDER_META[sel_provider]["models"]
                    cur_model = agent.get("model", models[0])
                    sel_model = st.selectbox(
                        "모델", models,
                        index=models.index(cur_model) if cur_model in models else 0,
                        key=f"mod_{agent['id']}",
                    )
                    cfg["agents"][i]["model"] = sel_model
                with c3:
                    has_key = bool(cfg["providers"][sel_provider]["api_key"]) or sel_provider == "ollama"
                    st.markdown("<br>", unsafe_allow_html=True)
                    st.markdown("✅ 키 등록" if has_key else "❌ 키 없음")

    st.divider()
    st.subheader("실행 설정")
    run_cfg = cfg.get("run", {})
    c1, c2 = st.columns(2)
    with c1:
        cost = st.number_input("최대 비용 한도 ($)", 1.0, 50.0, run_cfg.get("max_cost", 10.0), 1.0)
        cfg["run"]["max_cost"] = cost
    with c2:
        rounds = st.slider("실행 라운드 수", 1, 10, run_cfg.get("n_rounds", 5))
        cfg["run"]["n_rounds"] = rounds

    st.divider()
    st.subheader("➕ 에이전트 추가")
    with st.form("add_agent"):
        c1, c2, c3 = st.columns([1, 3, 3])
        with c1: icon = st.selectbox("아이콘", ["🧑‍💼","📊","🎨","📝","🔒","📱","🌐","💡","🛡","📈","🧪","📣"])
        with c2: name = st.text_input("이름", placeholder="예: 보안 전문가")
        with c3:
            new_provider = st.selectbox("프로바이더", list(PROVIDER_META.keys()),
                                        format_func=lambda x: f"{PROVIDER_META[x]['icon']} {PROVIDER_META[x]['label']}",
                                        key="new_provider")
        c4, c5 = st.columns(2)
        with c4: new_model = st.selectbox("모델", PROVIDER_META[new_provider]["models"], key="new_model")
        with c5: desc = st.text_input("역할 설명", placeholder="예: 보안 취약점을 분석합니다.")

        if st.form_submit_button("추가", use_container_width=True):
            if name and desc:
                cfg["agents"].append({
                    "id": f"custom_{len(cfg['agents'])}", "name": name, "icon": icon,
                    "role_class": "custom", "enabled": True, "deletable": True,
                    "provider": new_provider, "model": new_model, "description": desc,
                })
                save_settings(cfg); st.success(f"'{name}' 추가됨!"); st.rerun()

    if st.button("💾 에이전트 저장", type="primary", key="save_ag"):
        save_settings(cfg); st.success("저장됐습니다!")


# ════════════════════════════════════════════════════════════
# TAB 3: 실행
# ════════════════════════════════════════════════════════════
with tab3:
    st.subheader("🚀 프로젝트 실행")

    active = [a for a in cfg["agents"] if a["enabled"]]
    if active:
        st.markdown("**에이전트 팀 구성:**")
        cols = st.columns(len(active))
        for col, ag in zip(cols, active):
            with col:
                st.markdown(
                    f'<div style="border:1px solid #ddd;border-radius:8px;padding:10px;text-align:center">'
                    f'<div style="font-size:24px">{ag["icon"]}</div>'
                    f'<b>{ag["name"]}</b><br>'
                    f'<small>{PROVIDER_META[ag["provider"]]["icon"]} {ag["model"]}</small>'
                    f'</div>',
                    unsafe_allow_html=True,
                )
    st.divider()

    idea = st.text_area("💡 아이디어 입력", placeholder="예: 할일 관리 웹앱\n예: 가계부 앱\n예: 날씨 알림 봇", height=120)
    c1, c2 = st.columns([3, 1])
    with c2:
        run_btn = st.button("🚀 실행", type="primary", use_container_width=True)

    if run_btn:
        if not idea.strip():
            st.warning("아이디어를 입력해주세요."); st.stop()
        if not active:
            st.warning("에이전트 설정 탭에서 최소 1개 이상 활성화하세요."); st.stop()

        missing = [ag["name"] for ag in active
                   if not cfg["providers"][ag["provider"]]["api_key"] and ag["provider"] != "ollama"]
        if missing:
            st.error(f"다음 에이전트의 API 키가 없습니다: {', '.join(missing)}\nAI 설정 탭에서 등록해주세요.")
            st.stop()

        import os
        for pid_e, pdata_e in cfg["providers"].items():
            key_env = {"anthropic": "ANTHROPIC_API_KEY", "openai": "OPENAI_API_KEY", "google": "GOOGLE_API_KEY"}.get(pid_e)
            if key_env and pdata_e["api_key"]:
                os.environ[key_env] = pdata_e["api_key"]

        # MetaGPT는 단일 전역 LLM 설정 사용 → 첫 번째 활성 에이전트 기준으로 동기화
        first = active[0]
        sync_metagpt_config(first["provider"], cfg["providers"][first["provider"]]["api_key"], first["model"])

        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        proj_dir  = OUTPUT_DIR / timestamp
        proj_dir.mkdir(parents=True, exist_ok=True)

        progress = st.progress(0, "시작 중...")
        log_area = st.container()

        try:
            from metagpt.config2 import config as mg_config
            from metagpt.roles import Architect, Engineer, ProductManager, ProjectManager, QaEngineer
            from metagpt.team import Team

            ROLE_MAP = {
                "ProductManager": ProductManager,
                "Architect":      Architect,
                "Engineer":       Engineer,
                "QaEngineer":     QaEngineer,
                "ProjectManager": ProjectManager,
            }

            mg_config.project_path = proj_dir
            mg_config.project_name = proj_dir.name
            team  = Team()
            roles = []

            for idx, ag in enumerate(active):
                progress.progress(int(idx / len(active) * 40) + 5, f"{ag['icon']} {ag['name']} 준비 중...")
                log_area.markdown(
                    f'<div style="border-left:4px solid #2196F3;background:#e8f4fd;border-radius:8px;padding:8px;margin:3px 0">'
                    f'<b>{ag["icon"]} {ag["name"]}</b>'
                    f'&nbsp;<small style="color:gray">{PROVIDER_META[ag["provider"]]["icon"]} {ag["model"]}</small><br>'
                    f'<small>{ag["description"]}</small></div>',
                    unsafe_allow_html=True,
                )
                rc = ag.get("role_class", "")
                if rc == "Engineer":
                    roles.append(Engineer(n_borg=1))
                elif rc in ROLE_MAP:
                    roles.append(ROLE_MAP[rc]())

            team.hire(roles)
            team.invest(investment=cfg["run"].get("max_cost", 10.0))
            team.run_project(idea.strip())

            progress.progress(50, "💻 개발 진행 중... (수 분 소요)")
            log_area.info("에이전트들이 작업 중입니다...")
            asyncio.run(team.run(n_round=cfg["run"].get("n_rounds", 5)))

            cfg["stats"]["projects"] += 1
            save_settings(cfg)
            progress.progress(100, "✅ 완료!")
            st.success("✅ 완료! 결과물 탭에서 확인하세요.")

        except ImportError as e:
            st.error(f"패키지 미설치: {e}\n`시작.command`를 다시 실행해주세요.")
        except Exception as e:
            err = str(e)
            if "field required" in err or "api_key" in err.lower():
                st.error("❌ API 키를 확인해주세요. AI 설정 탭에서 저장 후 다시 시도하세요.")
            else:
                st.error(f"❌ 오류: {err}")


# ════════════════════════════════════════════════════════════
# TAB 4: 결과물
# ════════════════════════════════════════════════════════════
with tab4:
    st.subheader("📁 결과물")
    projects = sorted([p for p in OUTPUT_DIR.iterdir() if p.is_dir()], reverse=True) if OUTPUT_DIR.exists() else []

    if not projects:
        st.info("아직 실행한 프로젝트가 없습니다. 실행 탭에서 시작해보세요.")
    else:
        lang_map = {".py": "python", ".md": "markdown", ".json": "json", ".txt": "text",
                    ".js": "javascript", ".html": "html", ".sh": "bash"}
        for proj in projects:
            files = [f for f in proj.rglob("*") if f.is_file()]
            with st.expander(f"🗂 {proj.name}  ({len(files)}개 파일)"):
                for f in sorted(files):
                    with st.expander(f"📄 {f.relative_to(proj)}", expanded=False):
                        try:
                            st.code(f.read_text(encoding="utf-8"), language=lang_map.get(f.suffix, "text"))
                        except Exception:
                            st.warning("읽기 불가")
                if files:
                    buf = BytesIO()
                    with zipfile.ZipFile(buf, "w") as zf:
                        for f in files: zf.write(f, f.relative_to(proj))
                    buf.seek(0)
                    st.download_button("⬇️ 전체 다운로드", data=buf,
                                       file_name=f"{proj.name}.zip", mime="application/zip",
                                       key=f"dl_{proj.name}")
