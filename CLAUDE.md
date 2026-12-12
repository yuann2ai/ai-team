# ai-team

Orca 오케스트레이터-워커 팀 운영 가이드 저장소 (팀장 Claude + Antigravity 워커 4명, macOS).
GitHub: https://github.com/ParkJung-geun/ai-team (`main`). 이전 기록은 `yuann-n3n/ai-team`에 있다.

## 문서 역할

- `README.md` — 명령과 개념의 **기준 문서**. 운영 방식이 바뀌면 여기부터 고친다.
- `TEAM-SETUP.md` — 새 PC·새 프로젝트에서 팀을 잡는 **순서와 실제로 겪은 함정**. 진행은 이 순서를 따른다.
- `templates/kickoff/` — 킥오프 워커 4명 지시서 (`{{NAME}}`, `{{LEAD_WORKSPACE}}`, `{{LEAD_PATH}}` 치환).
- `tools/agy-account-rotate.py` — Antigravity 계정 자동 전환 (macOS, README 5절). 원본 `tools/agy-account-rotate.ps1`은 Windows 참고용.

## 세션 규칙

- 사용자와는 한국어로만 대화한다 (진행 중 메시지 포함).
- 팀장은 직접 코드 수정을 최소화하고, 워커 결과는 diff를 직접 확인한 뒤 병합한다.
- 커밋은 사용자가 요청할 때만. 메시지 끝에 저장소 지침의 `Co-Authored-By` 줄.
- push도 사용자가 요청할 때만. 로그인이 필요한 첫 push는 사용자가 직접 터미널에서 한다.
- 워커 킥오프(TEAM-SETUP 4절), 작업 스케줄러 등록(5절)처럼 사용량을 쓰거나 PC 설정을 바꾸는 일은 사용자에게 먼저 묻는다.
- 새로 겪은 함정이나 바뀐 운영 방식은 `TEAM-SETUP.md`(필요하면 `README.md`)에 반드시 반영한다.

## 이 저장소 환경 (macOS, 2026-12-12 확인)

- 원본은 Windows PC에서 운영했고, 이 Mac용 포팅은 `mac-port` 브랜치에서 진행했다.
- Orca `1.4.306`. `orca agent installed`에는 `claude`·`gemini`·`antigravity`가 있다 (2026-12-12 확인).
- `claude`는 `~/.local/bin/claude` 래퍼로 실행된다 (README 2절). `claude --version`이 동작한다.
- Orca에 등록했다 (2026-12-12, 경로 `~/Downloads/ai-team`, setup 훅 비어 있음).
- 킥오프 4종은 2026-12-12에 실행해 모두 통과했다 (gemini-1 환경, gemini-2 격리, gemini-3 ask/reply, gemini-4 README 대조). 워커는 모두 세션을 닫았고, 킥오프 워크트리는 2026-12-12에 정리했다. `--repo path:<팀장 워크트리>` 선택자는 실제 워커로 검증했다.
- 계정 자동 전환은 맥용 `tools/agy-account-rotate.py`를 LaunchAgent `com.orca.agy-account-rotate`(10분 간격, 임계값 70)로 등록했다 (2026-12-12). launchd용 사본은 `~/Library/Application Support/agy-rotate/`에 있으며, 저장소 스크립트를 고치면 사본도 갱신한다.
- `tools/agy-account-rotate.ps1`은 Windows 참고용이며 실행하지 않는다.
