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

## 이 저장소 환경 (2026-12-17 확인, PC: hp-yuann)

- Orca 저장소 `ai-teams` (`C:\Users\hp-yuann\orca\projects\ai-teams`, 기본 브랜치 `master` = 빈 초기 커밋). 팀장 워크트리는 `C:\Users\hp-yuann\orca\workspaces\ai-teams\onboarding` (브랜치 `yuann/onboarding`, `origin/main` 추적). 원격 `origin` = `https://yuann2ai@github.com/yuann2ai/ai-team.git`.
- 기본 브랜치가 `master`(빈 커밋)이므로 `new-child` 워커에는 반드시 `--base-branch yuann/onboarding`을 준다 (4절 스크립트가 자동으로 넣음).
- Orca setup 훅은 비어 있음 → `--setup skip` 필요 없음.
- 도구: Orca `1.4.312`, `agy` `1.5.32`, claude는 `%USERPROFILE%\.local\bin\claude.cmd` 래퍼(2026-12-17 등록). node·npm·pnpm은 설치되어 있지 않다.
- Antigravity 계정은 2026-12-19 기준 Orca에 4개 등록되어 있다 (`yuann2ai`(활성), `studyuann`, `bch4980`, `bch4981`). `yuann2ai`·`studyuann`은 2026-12-19에 Pro로 올려 한도가 늘었다. 계정 자동 전환 작업 스케줄러 `Orca agy account rotate`는 2026-12-19에 등록했다 (10분마다, `-Threshold 70`, 스크립트는 이 팀장 워크트리의 `tools\agy-account-rotate.ps1`, 로그 `%LOCALAPPDATA%\agy-rotate\rotate.log`). 팀장 워크트리를 지우거나 옮기면 다시 등록한다. 이후 스케줄러 변경·재등록은 사용자에게 먼저 묻는다.
- 킥오프 4종은 2026-12-17에 모두 통과했다 (gemini-1은 node 미설치만 기준과 다름). gemini-4 후속 README 수정은 Antigravity 한도(2026-12-21 22:10 KST 초기화)로 취소하고 팀장이 직접 했다. gemini-1~4 모두 release했고 워크트리는 남아 있다.

## 이전 PC 환경 (2026-12-10, PC: omen_yuann) — 기록용

- 독립 저장소 `C:\Users\omen_yuann\orca\projects\ai-team` (기본 브랜치 `main`). 계정 자동 전환 스케줄러를 10분마다 `-Threshold 70`으로 등록했고, 킥오프 4종을 통과했다.
