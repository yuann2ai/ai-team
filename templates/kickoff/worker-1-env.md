[킥오프] {{NAME}}: 워커 환경 점검

너는 팀장(Claude, {{LEAD_WORKSPACE}} 워크스페이스)이 띄운 워커 {{NAME}}이다. 팀 킥오프 점검으로, README 1·2단계 환경이 워커 쪽에서도 정상인지 확인한다. 짧고 정확하게 끝내고, 보고는 한국어로 한다.

## 할 일 (모두 읽기 전용 명령)
1. 너의 워크트리에서 실행하고 결과(버전/경로, 실패 시 오류 첫 줄)를 기록한다. orca는 환경변수 ORCA_CLI_COMMAND가 있으면 그 경로로 실행한다.
   - git --version, orca --version, claude --version, where.exe claude
   - node --version, npm --version, pnpm --version
   - orca worktree current --json: displayName, branch, path, 부모 워크트리만 추린다.
2. 이 저장소의 Orca setup 훅(orca repo list --json 의 hookSettings.scripts.setup)을 확인하고, 1번 결과로 보아 이 PC에서 성공할 수 있는지 판단한다. 실패한다면 원인과 해결안을 제안한다. 직접 고치지 않는다.

## 제약
- 파일 생성·수정·삭제, 커밋, 브랜치 생성, 패키지 설치, PATH·Orca 설정 변경 금지.

## 보고 (worker_done)
- 도구별 결과 표 (도구 | 결과 | 비고)
- 현재 워크트리 정보
- setup 훅 판정: 성공 가능/불가, 근거, 해결안
도구가 없거나 명령이 실패한 것은 점검 결과다. 작업 실패가 아니다.
