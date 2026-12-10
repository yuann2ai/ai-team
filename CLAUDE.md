@common/SESSION_RULES.md

# claude_pjt

프로젝트마다 브랜치·워크트리 하나 (`number-lab`, `self-lab`, ...). `master`는 공통 파일(`common/`)만 갖는다.
새 프로젝트를 시작하면 이 아래에 프로젝트 설명과 규칙을 적는다. 공통 사용법은 `common/README.md`.

## ai-team (브랜치 `yuann2ai/ai-team`)

https://github.com/yuann2ai/ai-team (`main` @ `05575d5`)을 이 워크트리에 그대로 옮겨 온 것. 팀장 Claude + Antigravity 워커 4명 운영 가이드.
기준 문서는 `README.md`, 진행 순서는 `TEAM-SETUP.md`.

이 PC에서 확인한 차이 (2026-12-10):
- 저장소 `claude_pjt`의 Orca setup 훅이 `pnpm install`인데 `package.json`이 없음 → 워커는 항상 `--setup skip`.
- 기본 브랜치가 `master`라서 `new-child` 워커는 반드시 `--base-branch yuann2ai/ai-team`.
- README 5절의 스크립트 경로(`C:\Users\yuann2\...\n3n_claude\...`)는 원래 PC 기준. 이 PC에서는 `<이 워크트리>\tools\agy-account-rotate.ps1`.
