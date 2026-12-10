[킥오프] {{NAME}}: README와 실제 Orca CLI 대조

너는 팀장(Claude, {{LEAD_WORKSPACE}} 워크스페이스)이 띄운 워커 {{NAME}}이다. 팀 킥오프 점검으로, 팀 운영 가이드 README의 명령·플래그·동작 설명이 지금 설치된 Orca CLI(orca --version)와 맞는지 읽기 전용으로 검증한다. 보고는 한국어로 한다.

## 대상
- README (읽기 전용): {{LEAD_PATH}}\README.md
- CLI 도움말 (orca는 ORCA_CLI_COMMAND 경로로 실행): orca orchestration --help, 그리고 README에 나오는 각 하위 명령의 --help, orca agent installed --json, orca account list --help

## 할 일
1. README의 orca 명령·플래그·동작 설명마다 실제 --help 출력과 대조한다.
2. --agent ID 목록, worker-start 플래그, 워커 종료/keep-open 동작, --setup 옵션, --spec-file/--body-file 안내, 계정 전환 명령을 특히 확인한다.
3. --help 같은 읽기 전용 명령만 실행한다. 워커 시작, 워크트리 생성, 메시지 전송, 계정 전환 금지.

## 제약
- 어떤 파일도 생성·수정·삭제하지 않는다. 커밋 금지.

## 보고 (worker_done)
- 불일치 목록: README 줄 번호 | README 내용 | 실제 CLI(도움말 인용) | 수정 제안
- 맞는 것으로 확인된 설명 (짧게)
- README에 추가하면 좋을 항목
