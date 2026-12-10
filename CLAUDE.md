# ai-team

Orca 오케스트레이터-워커 팀 운영 가이드 저장소 (팀장 Claude + Antigravity 워커 4명, Windows).
GitHub: https://github.com/yuann2ai/ai-team (`main`). 이전 기록은 `yuann-n3n/ai-team`에 있다.

## 문서 역할

- `README.md` — 명령과 개념의 **기준 문서**. 운영 방식이 바뀌면 여기부터 고친다.
- `TEAM-SETUP.md` — 새 PC·새 프로젝트에서 팀을 잡는 **순서와 실제로 겪은 함정**. 진행은 이 순서를 따른다.
- `templates/kickoff/` — 킥오프 워커 4명 지시서 (`{{NAME}}`, `{{LEAD_WORKSPACE}}`, `{{LEAD_PATH}}` 치환).
- `tools/agy-account-rotate.ps1` — Antigravity 계정 자동 전환 (README 5절).

## 세션 규칙

- 사용자와는 한국어로만 대화한다 (진행 중 메시지 포함).
- 팀장은 직접 코드 수정을 최소화하고, 워커 결과는 diff를 직접 확인한 뒤 병합한다.
- 커밋은 사용자가 요청할 때만. 메시지 끝에 저장소 지침의 `Co-Authored-By` 줄.
- push도 사용자가 요청할 때만. 로그인이 필요한 첫 push는 사용자가 직접 터미널에서 한다.
- 워커 킥오프(TEAM-SETUP 4절), 작업 스케줄러 등록(5절)처럼 사용량을 쓰거나 PC 설정을 바꾸는 일은 사용자에게 먼저 묻는다.
- 새로 겪은 함정이나 바뀐 운영 방식은 `TEAM-SETUP.md`(필요하면 `README.md`)에 반드시 반영한다.

## 이 저장소 환경 (2026-12-10 확인, PC: omen_yuann)

- 독립 저장소로 받아 Orca에 등록: `C:\Users\omen_yuann\orca\projects\ai-team` (기본 브랜치 `main`, `origin/main` 추적).
- Orca setup 훅은 비어 있음 → 워커 시작 때 `--setup skip`이 꼭 필요하지는 않다.
- 팀장 워크트리 브랜치는 `main`이 아니므로 `new-child` 워커에는 `--base-branch <팀장 브랜치>`를 준다 (4절 스크립트가 자동으로 넣음).
- README 5절의 스크립트 경로(`C:\Users\yuann2\...\n3n_claude\...`)는 원래 PC 기준이다. 이 PC에서는 `<팀장 워크트리>\tools\agy-account-rotate.ps1`.
- 계정 자동 전환 작업 스케줄러 `Orca agy account rotate`는 2026-12-10에 등록했다 (10분마다, `-Threshold 70`, 스크립트는 이 팀장 워크트리의 `tools\agy-account-rotate.ps1`). 로그: `%LOCALAPPDATA%\agy-rotate\rotate.log`.
- 킥오프 4종은 2026-12-10에 모두 통과했다. 워커 gemini-1~4는 release했고, 워크트리는 사용자 요청으로 남겨 두었다.
