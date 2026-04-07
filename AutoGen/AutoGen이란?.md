# AutoGen이란?

## 개요

AutoGen은 Microsoft Research가 개발한 **멀티 에이전트 프레임워크**입니다.
여러 AI 에이전트가 서로 대화하고 협력하여 복잡한 작업을 수행할 수 있도록 설계되었습니다.

> "Build AI agents that collaborate to solve complex tasks"

---

## 버전 구분

| 버전 | 패키지명 | 상태 |
|------|---------|------|
| 0.2.x | `pyautogen` | 구버전 (레거시) |
| 0.4.x | `autogen-agentchat` | 현재 권장 버전 (완전 재설계) |

이 문서는 **0.4.x 기준**으로 작성되었습니다.

---

## 핵심 개념

### 1. Agent (에이전트)
- 특정 역할과 목표를 가진 AI 단위
- LLM + 도구(Tools) + 시스템 프롬프트로 구성
- 상태(State)를 유지하며 대화 진행

### 2. Team (팀)
- 여러 에이전트가 모여 협력하는 단위
- 에이전트 간 공유 컨텍스트로 일관된 작업 진행

### 3. Tool (도구)
- 에이전트가 실행할 수 있는 함수
- 웹 검색, 파일 읽기/쓰기, 코드 실행 등

### 4. Termination (종료 조건)
- 팀이 언제 작업을 멈출지 결정하는 조건
- 특정 키워드 감지, 최대 턴 수 도달 등

---

## 팀 유형

### RoundRobinGroupChat
```
에이전트 A → 에이전트 B → 에이전트 C → 에이전트 A → ...
```
- 순서대로 번갈아 발언
- 모든 발언은 전체 에이전트에게 공유
- 단순하고 예측 가능한 흐름

### SelectorGroupChat
```
오케스트레이터가 다음 발언자를 동적으로 선택
```
- LLM이 상황에 맞는 에이전트를 선택
- 복잡한 조건 분기에 적합

### Swarm
```
에이전트가 직접 다음 에이전트를 지목
```
- 핸드오프(Handoff) 기반
- 가장 유연한 구조

---

## 다른 프레임워크와 비교

| 항목 | AutoGen | CrewAI | LangGraph |
|------|---------|--------|-----------|
| 학습 난이도 | 중간 | 낮음 | 높음 |
| 유연성 | 높음 | 중간 | 매우 높음 |
| 에이전트 통신 | 대화 방식 | 역할 위임 | 그래프 노드 |
| Claude 지원 | 실험적 | 공식 | 공식 |
| 적합한 용도 | 협력 작업 | 역할 분담 | 복잡한 흐름 |

---

## 1인 사업가 활용 시나리오

```
아이디어 입력
    ↓
[기획자 에이전트]  → PRD 문서 작성
    ↓
[아키텍트 에이전트] → 기술 설계서 작성
    ↓
[개발자 에이전트]  → 코드 구현
    ↓
[검토자 에이전트]  → 코드 리뷰 및 피드백
    ↓
승인 또는 수정 루프
```

---

## 참고 링크

- 공식 문서: https://microsoft.github.io/autogen/stable/
- GitHub: https://github.com/microsoft/autogen
- Anthropic 연동 가이드: https://microsoft.github.io/autogen/stable/user-guide/agentchat-user-guide/tutorial/models.html
