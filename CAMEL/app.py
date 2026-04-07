"""
CAMEL 대시보드
탭: AI 설정 / 역할 설정 / 실행 / 결과물
에이전트별 개별 모델/프로바이더 설정 지원
"""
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
    "anthropic": {"label": "Anthropic",      "icon": "🟠", "models": ["claude-opus-4-6", "claude-sonnet-4-6", "claude-haiku-4-5-20251001"],
                  "platform": "ANTHROPIC"},
    "openai":    {"label": "OpenAI",          "icon": "🟢", "models": ["gpt-4o", "gpt-4o-mini", "o1-preview"],
                  "platform": "OPENAI"},
    "google":    {"label": "Google (Gemini)", "icon": "🔵", "models": ["gemini-1.5-pro", "gemini-1.5-flash", "gemini-2.0-flash"],
                  "platform": "OPENAI"},   # CAMEL uses OpenAI-compat for Google
    "ollama":    {"label": "Ollama (로컬)",  "icon": "⚫", "models": ["llama3.2", "mistral", "qwen2.5-coder"],
                  "platform": "OLLAMA"},
}

DEFAULT_SETTINGS = {
    "providers": {
        "anthropic": {"api_key": "", "base_url": ""},
        "openai":    {"api_key": "", "base_url": ""},
        "google":    {"api_key": "", "base_url": ""},
        "ollama":    {"api_key": "", "base_url": "http://localhost:11434"},
    },
    "agents": [
        {"id": "assistant", "name": "어시스턴트", "icon": "🤖", "role": "시니어 풀스택 개발자",
         "enabled": True, "deletable": False,
         "provider": "anthropic", "model": "claude-opus-4-6",
         "description": "태스크를 실행하는 역할입니다."},
        {"id": "user_agent", "name": "유저 역할",  "icon": "👤", "role": "제품 기획자",
         "enabled": True, "deletable": False,
         "provider": "anthropic", "model": "claude-sonnet-4-6",
         "description": "지시를 내리는 역할입니다."},
    ],
    "max_turns": 15,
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


# ── 앱 설정 ───────────────────────────────────────────────────
st.set_page_config(page_title="CAMEL 대시보드", page_icon="🐫", layout="wide")

if "settings" not in st.session_state:
    st.session_state.settings = load_settings()
cfg = st.session_state.settings

st.title("🐫 CAMEL 대시보드")

agents = cfg["agents"]
asst   = next((a for a in agents if a["id"] == "assistant"), agents[0] if agents else {})
user_a = next((a for a in agents if a["id"] == "user_agent"), agents[1] if len(agents) > 1 else {})

col1, col2, col3 = st.columns(3)
col1.metric("어시스턴트", f"{PROVIDER_META.get(asst.get('provider','anthropic'),{}).get('icon','🟠')} {asst.get('role', '-')}")
col2.metric("유저 역할",  f"{PROVIDER_META.get(user_a.get('provider','anthropic'),{}).get('icon','🟠')} {user_a.get('role', '-')}")
col3.metric("완료 프로젝트", f"{cfg['stats']['projects']}개")
st.divider()

tab1, tab2, tab3, tab4 = st.tabs(["⚙️ AI 설정", "🤖 역할 설정", "🚀 실행", "📁 결과물"])


# ════════════════════════════════════════════════════════════
# TAB 1: AI 설정 (API 키 관리)
# ════════════════════════════════════════════════════════════
with tab1:
    st.subheader("⚙️ AI 프로바이더 API 키 설정")
    st.caption("각 프로바이더의 API 키를 등록하세요. 에이전트별 모델은 역할 설정에서 선택합니다.")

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
# TAB 2: 역할 설정 (에이전트별 역할·모델 선택)
# ════════════════════════════════════════════════════════════
with tab2:
    st.subheader("🤖 역할극 설정")
    st.caption("CAMEL은 두 에이전트가 역할극으로 대화하며 태스크를 완성합니다. 각 에이전트의 역할과 AI 모델을 개별 설정할 수 있습니다.")

    for i, agent in enumerate(cfg["agents"]):
        with st.container(border=True):
            h1, h2 = st.columns([1, 11])
            with h1:
                st.markdown(f"<div style='font-size:28px;text-align:center'>{agent['icon']}</div>", unsafe_allow_html=True)
            with h2:
                st.markdown(f"**{agent['name']}**&nbsp;&nbsp;<small style='color:gray'>{agent['description']}</small>",
                            unsafe_allow_html=True)

            # 역할명
            role_val = st.text_input(
                "역할 이름", value=agent.get("role", ""),
                key=f"role_{agent['id']}",
                placeholder="예: 시니어 풀스택 개발자",
                help="이 에이전트가 맡을 역할을 입력하세요."
            )
            cfg["agents"][i]["role"] = role_val

            # 프로바이더 + 모델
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
    turns = st.slider("최대 대화 턴 수", 5, 30, cfg.get("max_turns", 15))
    cfg["max_turns"] = turns

    st.divider()
    st.subheader("⚡ 역할 프리셋")
    PRESETS = [
        ("💻 개발 팀",    "시니어 풀스택 개발자", "제품 기획자"),
        ("🎨 디자인 팀",  "UI/UX 디자이너",        "제품 기획자"),
        ("🔒 보안 팀",    "보안 엔지니어",          "개발자"),
        ("📣 마케팅 팀",  "디지털 마케팅 전문가",   "스타트업 창업자"),
        ("📈 전략 팀",    "비즈니스 전략가",         "스타트업 창업자"),
        ("🧪 QA 팀",      "QA 엔지니어",             "개발자"),
    ]
    cols = st.columns(3)
    for i, (label, asst_role, user_role) in enumerate(PRESETS):
        with cols[i % 3]:
            if st.button(label, use_container_width=True, key=f"preset_{i}"):
                for j, ag in enumerate(cfg["agents"]):
                    if ag["id"] == "assistant":
                        cfg["agents"][j]["role"] = asst_role
                    elif ag["id"] == "user_agent":
                        cfg["agents"][j]["role"] = user_role
                save_settings(cfg); st.rerun()

    if st.button("💾 역할 저장", type="primary", key="save_roles"):
        save_settings(cfg); st.success("저장됐습니다!")


# ════════════════════════════════════════════════════════════
# TAB 3: 실행
# ════════════════════════════════════════════════════════════
with tab3:
    st.subheader("🚀 역할극 실행")

    asst_ag = next((a for a in cfg["agents"] if a["id"] == "assistant"), None)
    user_ag = next((a for a in cfg["agents"] if a["id"] == "user_agent"), None)

    if asst_ag and user_ag:
        c1, c2 = st.columns(2)
        with c1:
            st.markdown(
                f'<div style="border:1px solid #ddd;border-radius:8px;padding:12px;text-align:center">'
                f'<div style="font-size:28px">{asst_ag["icon"]}</div>'
                f'<b>{asst_ag["name"]}</b><br>'
                f'<span style="color:#555">{asst_ag.get("role","역할 미설정")}</span><br>'
                f'<small>{PROVIDER_META[asst_ag["provider"]]["icon"]} {asst_ag["model"]}</small>'
                f'</div>',
                unsafe_allow_html=True,
            )
        with c2:
            st.markdown(
                f'<div style="border:1px solid #ddd;border-radius:8px;padding:12px;text-align:center">'
                f'<div style="font-size:28px">{user_ag["icon"]}</div>'
                f'<b>{user_ag["name"]}</b><br>'
                f'<span style="color:#555">{user_ag.get("role","역할 미설정")}</span><br>'
                f'<small>{PROVIDER_META[user_ag["provider"]]["icon"]} {user_ag["model"]}</small>'
                f'</div>',
                unsafe_allow_html=True,
            )
    st.divider()

    task = st.text_area("💡 태스크 입력", placeholder="예: 할일 관리 CLI 앱을 만들어주세요.\n예: SaaS 마케팅 전략을 세워주세요.", height=120)
    c1, c2 = st.columns([3, 1])
    with c2:
        run_btn = st.button("🚀 실행", type="primary", use_container_width=True)

    if run_btn:
        if not task.strip():
            st.warning("태스크를 입력해주세요."); st.stop()
        if not asst_ag or not user_ag:
            st.error("어시스턴트와 유저 역할 에이전트가 모두 필요합니다."); st.stop()

        missing = []
        for ag in [asst_ag, user_ag]:
            if not cfg["providers"][ag["provider"]]["api_key"] and ag["provider"] != "ollama":
                missing.append(ag["name"])
        if missing:
            st.error(f"다음 에이전트의 API 키가 없습니다: {', '.join(missing)}\nAI 설정 탭에서 등록해주세요.")
            st.stop()

        import os
        env_map = {"anthropic": "ANTHROPIC_API_KEY", "openai": "OPENAI_API_KEY", "google": "GOOGLE_API_KEY"}
        for pid_e, pdata_e in cfg["providers"].items():
            key_env = env_map.get(pid_e)
            if key_env and pdata_e["api_key"]:
                os.environ[key_env] = pdata_e["api_key"]

        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        proj_dir  = OUTPUT_DIR / timestamp
        proj_dir.mkdir(parents=True, exist_ok=True)

        st.divider()
        progress = st.progress(0, "시작 중...")
        conv_box = st.container()

        try:
            from camel.models import ModelFactory
            from camel.types import ModelPlatformType
            from camel.societies import RolePlaying

            def _make_model(ag: dict):
                platform_map = {
                    "anthropic": ModelPlatformType.ANTHROPIC,
                    "openai":    ModelPlatformType.OPENAI,
                    "google":    ModelPlatformType.OPENAI,   # CAMEL uses OpenAI-compat for Gemini
                    "ollama":    ModelPlatformType.OLLAMA,
                }
                return ModelFactory.create(
                    model_platform=platform_map.get(ag["provider"], ModelPlatformType.ANTHROPIC),
                    model_type=ag["model"],
                )

            asst_model = _make_model(asst_ag)
            user_model = _make_model(user_ag)

            session = RolePlaying(
                assistant_role_name=asst_ag.get("role", "개발자"),
                user_role_name=user_ag.get("role", "기획자"),
                task_prompt=task.strip(),
                assistant_agent_kwargs={"model": asst_model},
                user_agent_kwargs={"model": user_model},
                with_task_specify=True,
            )

            progress.progress(20, "역할극 시작...")
            logs = []
            user_response = None
            max_turns = cfg.get("max_turns", 15)

            for turn in range(max_turns):
                pct = int(20 + (turn / max_turns) * 70)
                progress.progress(pct, f"대화 진행 중... ({turn+1}/{max_turns}턴)")

                assistant_response, user_response = session.step(user_response)
                u_content = user_response.msg.content
                a_content = assistant_response.msg.content

                conv_box.markdown(
                    f'<div style="border-left:4px solid #2196F3;background:#e8f4fd;border-radius:8px;padding:10px;margin:4px 0">'
                    f'<b>{user_ag["icon"]} {user_ag.get("role","기획자")} — Turn {turn+1}</b>'
                    f'&nbsp;<small style="color:gray">{PROVIDER_META[user_ag["provider"]]["icon"]} {user_ag["model"]}</small><br>'
                    f'<small>{u_content[:500]}</small></div>',
                    unsafe_allow_html=True,
                )
                conv_box.markdown(
                    f'<div style="border-left:4px solid #4CAF50;background:#e8fdf0;border-radius:8px;padding:10px;margin:4px 0">'
                    f'<b>{asst_ag["icon"]} {asst_ag.get("role","개발자")} — Turn {turn+1}</b>'
                    f'&nbsp;<small style="color:gray">{PROVIDER_META[asst_ag["provider"]]["icon"]} {asst_ag["model"]}</small><br>'
                    f'<small>{a_content[:500]}</small></div>',
                    unsafe_allow_html=True,
                )
                logs.append({"turn": turn+1, "user": u_content, "assistant": a_content})

                if "CAMEL_TASK_DONE" in a_content or "CAMEL_TASK_DONE" in u_content:
                    break

            import json as _json
            (proj_dir / "conversation.json").write_text(_json.dumps(logs, ensure_ascii=False, indent=2), encoding="utf-8")
            (proj_dir / "task.md").write_text(
                f"# 태스크\n\n{task}\n\n# 역할\n"
                f"- 어시스턴트: {asst_ag.get('role','')} ({PROVIDER_META[asst_ag['provider']]['label']} / {asst_ag['model']})\n"
                f"- 유저: {user_ag.get('role','')} ({PROVIDER_META[user_ag['provider']]['label']} / {user_ag['model']})",
                encoding="utf-8",
            )

            cfg["stats"]["projects"] += 1
            save_settings(cfg)
            progress.progress(100, "✅ 완료!")
            st.success("✅ 완료! 결과물 탭에서 확인하세요.")

        except ImportError as e:
            st.error(f"패키지 미설치: {e}\n`./install.sh`를 실행해주세요.")
        except Exception as e:
            st.error(f"오류: {e}")


# ════════════════════════════════════════════════════════════
# TAB 4: 결과물
# ════════════════════════════════════════════════════════════
with tab4:
    st.subheader("📁 결과물")
    projects = sorted([p for p in OUTPUT_DIR.iterdir() if p.is_dir()], reverse=True) if OUTPUT_DIR.exists() else []

    if not projects:
        st.info("아직 실행한 프로젝트가 없습니다.")
    else:
        for proj in projects:
            files = [f for f in proj.rglob("*") if f.is_file()]
            with st.expander(f"🗂 {proj.name}  ({len(files)}개 파일)"):
                for f in sorted(files):
                    with st.expander(f"📄 {f.relative_to(proj)}", expanded=False):
                        try:
                            lang = {"json": "json", ".md": "markdown"}.get(f.suffix.lower(), "text")
                            st.code(f.read_text(encoding="utf-8"), language=lang)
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
