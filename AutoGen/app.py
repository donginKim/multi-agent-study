"""
AutoGen 대시보드
탭: AI 설정 / 에이전트 설정 / 실행 / 결과물
에이전트별 개별 모델/프로바이더 설정 지원
"""
import asyncio
import json
import re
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
    "anthropic": {"label": "Anthropic",     "icon": "🟠", "models": ["claude-opus-4-6", "claude-sonnet-4-6", "claude-haiku-4-5-20251001"]},
    "openai":    {"label": "OpenAI",         "icon": "🟢", "models": ["gpt-4o", "gpt-4o-mini", "o1-preview"]},
    "google":    {"label": "Google (Gemini)","icon": "🔵", "models": ["gemini-1.5-pro", "gemini-1.5-flash", "gemini-2.0-flash"]},
    "ollama":    {"label": "Ollama (로컬)", "icon": "⚫", "models": ["llama3.2", "mistral", "qwen2.5-coder"]},
}

DEFAULT_SETTINGS = {
    "providers": {
        "anthropic": {"api_key": "", "base_url": ""},
        "openai":    {"api_key": "", "base_url": ""},
        "google":    {"api_key": "", "base_url": ""},
        "ollama":    {"api_key": "", "base_url": "http://localhost:11434"},
    },
    "agents": [
        {"id": "planner",   "name": "기획자", "icon": "🗂",  "enabled": True,  "deletable": False,
         "provider": "anthropic", "model": "claude-opus-4-6",
         "description": "요구사항을 분석하고 PRD를 작성합니다."},
        {"id": "developer", "name": "개발자", "icon": "💻",  "enabled": True,  "deletable": False,
         "provider": "anthropic", "model": "claude-sonnet-4-6",
         "description": "실제 동작하는 코드를 구현합니다."},
        {"id": "reviewer",  "name": "검토자", "icon": "🔍",  "enabled": True,  "deletable": False,
         "provider": "anthropic", "model": "claude-opus-4-6",
         "description": "코드를 리뷰하고 피드백합니다."},
    ],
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

def make_client(provider: str, model: str, cfg: dict):
    """에이전트별 AI 클라이언트 생성"""
    api_key  = cfg["providers"][provider]["api_key"]
    base_url = cfg["providers"][provider].get("base_url", "")

    if provider == "anthropic":
        from autogen_ext.models.anthropic import AnthropicChatCompletionClient
        return AnthropicChatCompletionClient(model=model)
    elif provider == "google":
        from autogen_ext.models.openai import OpenAIChatCompletionClient
        return OpenAIChatCompletionClient(
            model=model,
            base_url="https://generativelanguage.googleapis.com/v1beta/openai/",
            api_key=api_key,
        )
    elif provider == "ollama":
        from autogen_ext.models.ollama import OllamaChatCompletionClient
        return OllamaChatCompletionClient(model=model, host=base_url or "http://localhost:11434")
    else:
        from autogen_ext.models.openai import OpenAIChatCompletionClient
        return OpenAIChatCompletionClient(model=model)

# ── 앱 설정 ───────────────────────────────────────────────────
st.set_page_config(page_title="AutoGen 대시보드", page_icon="⚡", layout="wide")

if "settings" not in st.session_state:
    st.session_state.settings = load_settings()
cfg = st.session_state.settings

st.title("⚡ AutoGen 대시보드")

active_agents = [a for a in cfg["agents"] if a["enabled"]]
col1, col2, col3 = st.columns(3)
col1.metric("활성 에이전트", f"{len(active_agents)}개")
col2.metric("완료 프로젝트", f"{cfg['stats']['projects']}개")

# 에이전트별 모델 요약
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
                    base_url = st.text_input("Base URL", value=pdata.get("base_url","http://localhost:11434"), key=f"url_{pid}")
                    cfg["providers"][pid]["base_url"] = base_url
                    st.caption("Ollama는 API 키 없이 로컬에서 무료로 실행됩니다.")
                else:
                    link_map = {"anthropic":"https://console.anthropic.com","openai":"https://platform.openai.com","google":"https://aistudio.google.com"}
                    api_key = st.text_input(
                        f"API 키",
                        value=pdata["api_key"],
                        type="password",
                        key=f"key_{pid}",
                        placeholder="키를 입력하세요",
                        help=f"발급: {link_map.get(pid,'')}"
                    )
                    cfg["providers"][pid]["api_key"] = api_key
                    has_key = bool(pdata["api_key"])
                    st.caption("✅ 등록됨" if has_key else "❌ 미등록")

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
            # 헤더 행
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
                # 모델 선택 행
                c1, c2, c3 = st.columns([3, 4, 1])
                with c1:
                    provider_options = list(PROVIDER_META.keys())
                    cur_provider = agent.get("provider", "anthropic")
                    sel_provider = st.selectbox(
                        "프로바이더",
                        provider_options,
                        index=provider_options.index(cur_provider) if cur_provider in provider_options else 0,
                        key=f"prov_{agent['id']}",
                        format_func=lambda x: f"{PROVIDER_META[x]['icon']} {PROVIDER_META[x]['label']}",
                    )
                    cfg["agents"][i]["provider"] = sel_provider

                with c2:
                    models = PROVIDER_META[sel_provider]["models"]
                    cur_model = agent.get("model", models[0])
                    sel_model = st.selectbox(
                        "모델",
                        models,
                        index=models.index(cur_model) if cur_model in models else 0,
                        key=f"mod_{agent['id']}",
                    )
                    cfg["agents"][i]["model"] = sel_model

                with c3:
                    # API 키 등록 상태
                    has_key = bool(cfg["providers"][sel_provider]["api_key"]) or sel_provider == "ollama"
                    st.markdown("<br>", unsafe_allow_html=True)
                    st.markdown("✅ 키 등록" if has_key else "❌ 키 없음")

    st.divider()

    # 에이전트 추가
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
        with c4:
            new_model = st.selectbox("모델", PROVIDER_META[new_provider]["models"], key="new_model")
        with c5:
            desc = st.text_input("역할 설명", placeholder="예: 코드 보안 취약점을 분석합니다.")

        if st.form_submit_button("추가", use_container_width=True):
            if name and desc:
                cfg["agents"].append({
                    "id": f"custom_{len(cfg['agents'])}",
                    "name": name, "icon": icon, "enabled": True, "deletable": True,
                    "provider": new_provider, "model": new_model, "description": desc,
                })
                save_settings(cfg)
                st.success(f"'{name}' 추가됨!")
                st.rerun()

    if st.button("💾 에이전트 저장", type="primary", key="save_agents"):
        save_settings(cfg)
        st.success("저장됐습니다!")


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

    idea = st.text_area("💡 아이디어 입력", placeholder="예: 할일 관리 앱\n예: 가계부 프로그램", height=120)
    c1, c2 = st.columns([3, 1])
    with c2:
        run_btn = st.button("🚀 실행", type="primary", use_container_width=True)

    if run_btn:
        if not idea.strip():
            st.warning("아이디어를 입력해주세요."); st.stop()
        if not active:
            st.warning("에이전트 설정 탭에서 최소 1개 이상 활성화하세요."); st.stop()

        # API 키 검증
        missing = [ag["name"] for ag in active
                   if not cfg["providers"][ag["provider"]]["api_key"] and ag["provider"] != "ollama"]
        if missing:
            st.error(f"다음 에이전트의 API 키가 없습니다: {', '.join(missing)}\nAI 설정 탭에서 등록해주세요.")
            st.stop()

        import os
        for pid_e, pdata_e in cfg["providers"].items():
            key_env = {"anthropic":"ANTHROPIC_API_KEY","openai":"OPENAI_API_KEY","google":"GOOGLE_API_KEY"}.get(pid_e)
            if key_env and pdata_e["api_key"]:
                os.environ[key_env] = pdata_e["api_key"]

        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        proj_dir  = OUTPUT_DIR / timestamp
        proj_dir.mkdir(parents=True, exist_ok=True)

        progress = st.progress(0, "시작 중...")
        log_box  = st.container()

        try:
            from autogen_agentchat.agents import AssistantAgent
            from autogen_agentchat.teams import SelectorGroupChat
            from autogen_agentchat.conditions import TextMentionTermination
            from autogen_agentchat.ui import Console

            COLORS = {"기획자":"#e8f4fd","개발자":"#e8fdf0","검토자":"#fdf5e8"}
            BORDERS = {"기획자":"#2196F3","개발자":"#4CAF50","검토자":"#FF9800"}

            agent_objs = []
            for idx, ag in enumerate(active):
                progress.progress(int(idx/len(active)*30)+5, f"{ag['icon']} {ag['name']} 준비 중...")
                log_box.markdown(
                    f'<div style="border-left:4px solid {BORDERS.get(ag["name"],"#9C27B0")};'
                    f'background:{COLORS.get(ag["name"],"#f3e8fd")};border-radius:8px;padding:8px;margin:3px 0">'
                    f'<b>{ag["icon"]} {ag["name"]}</b>'
                    f'&nbsp;<small style="color:gray">{PROVIDER_META[ag["provider"]]["icon"]} {ag["model"]}</small><br>'
                    f'<small>{ag["description"]}</small></div>',
                    unsafe_allow_html=True,
                )
                sys_msgs = {
                    "기획자": "당신은 제품 기획 전문가입니다. 아이디어를 분석해 PRD를 작성하세요. 완료 후 'PLAN_DONE'을 출력하세요.",
                    "개발자": "당신은 시니어 개발자입니다. ```파일명\\n코드``` 형식으로 완전한 소스코드를 작성하세요. 완료 후 'CODE_DONE'을 출력하세요.",
                    "검토자": "당신은 시니어 테크 리드입니다. 코드를 검토하고 피드백을 주세요. 문제 없으면 'APPROVE'를 출력하세요.",
                }
                client = make_client(ag["provider"], ag["model"], cfg)
                agent_objs.append(AssistantAgent(
                    name=ag["id"],
                    model_client=client,
                    system_message=sys_msgs.get(ag["name"], ag["description"] + " 완료 후 'DONE'을 출력하세요."),
                ))

            # 오케스트레이터는 첫 번째 활성 에이전트 모델 사용
            orch_client = make_client(active[0]["provider"], active[0]["model"], cfg)
            team = SelectorGroupChat(
                participants=agent_objs,
                model_client=orch_client,
                termination_condition=TextMentionTermination("APPROVE"),
                max_turns=15,
            )

            progress.progress(50, "실행 중... (수 분 소요)")
            result = asyncio.run(Console(team.run_stream(task=idea.strip())))
            progress.progress(90, "결과물 저장 중...")

            for msg in result.messages:
                src     = getattr(msg, "source", "")
                content = getattr(msg, "content", "")
                if not isinstance(content, str): continue
                if src == "planner":
                    (proj_dir / "PRD.md").write_text(content, encoding="utf-8")
                if src == "developer":
                    for fname, code in re.findall(r"```([\w./\-]+)\n([\s\S]*?)```", content):
                        (proj_dir / Path(fname).name).write_text(code.strip(), encoding="utf-8")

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
        st.info("아직 실행한 프로젝트가 없습니다. 실행 탭에서 시작해보세요.")
    else:
        lang_map = {".py":"python",".md":"markdown",".json":"json",".txt":"text",".js":"javascript",".html":"html",".sh":"bash"}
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
