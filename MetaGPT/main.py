"""
1인 사업가용 MetaGPT 멀티 에이전트 시스템

에이전트 구성:
  기획자 (ProductManager + Architect) → PRD 및 설계 문서 작성
  개발자 (Engineer)                   → 실제 코드 구현
  검토자 (QaEngineer)                 → 코드 리뷰 및 테스트
"""
import asyncio
from datetime import datetime
from pathlib import Path

from metagpt.config2 import config
from metagpt.logs import logger
from metagpt.roles import Architect, Engineer, ProductManager, QaEngineer
from metagpt.team import Team


async def run_project(idea: str, output_dir: Path):
    """기획자 → 개발자 → 검토자 순서로 프로젝트를 진행합니다."""

    # 결과물 저장 경로 설정
    config.project_path = output_dir
    config.project_name = output_dir.name

    # 팀 구성
    team = Team()
    team.hire([
        ProductManager(),    # 기획자: PRD 작성, 요구사항 분석
        Architect(),         # 기획자: 시스템 설계, API 설계
        Engineer(n_borg=1),  # 개발자: 코드 구현 (n_borg=병렬 개발자 수)
        QaEngineer(),        # 검토자: 코드 리뷰, 테스트 작성
    ])

    team.invest(investment=10.0)  # 최대 API 비용 $10 제한
    team.run_project(idea)

    # 실행
    await team.run(n_round=5)


async def main():
    print("\n" + "=" * 60)
    print("  MetaGPT - 기획자 / 개발자 / 검토자 멀티 에이전트")
    print("=" * 60)
    print()
    print("  에이전트 역할:")
    print("  [기획자] ProductManager → PRD 작성, 요구사항 정리")
    print("  [기획자] Architect      → 시스템 설계, API 명세")
    print("  [개발자] Engineer       → 실제 코드 구현")
    print("  [검토자] QaEngineer     → 코드 리뷰, 테스트 작성")
    print()
    print("=" * 60)

    idea = input("\n아이디어 입력 (종료: Ctrl+C): ").strip()
    if not idea:
        print("아이디어를 입력해주세요.")
        return

    # 결과물 저장 경로: output/YYYYMMDD_HHMMSS/
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    output_dir = Path(__file__).parent / "output" / timestamp
    output_dir.mkdir(parents=True, exist_ok=True)

    print(f"\n프로젝트 시작...")
    print(f"결과물 저장: {output_dir}\n")
    print("=" * 60 + "\n")

    await run_project(idea, output_dir)

    print("\n" + "=" * 60)
    print(f"  완료! 결과물 위치: {output_dir}")
    print("=" * 60)
    print()
    print("  생성된 파일:")
    for f in sorted(output_dir.rglob("*")):
        if f.is_file():
            print(f"  - {f.relative_to(output_dir)}")


if __name__ == "__main__":
    asyncio.run(main())
