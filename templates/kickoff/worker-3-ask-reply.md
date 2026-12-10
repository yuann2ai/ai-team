[킥오프] {{NAME}}: 팀장 ask/reply 왕복 확인

너는 팀장(Claude, {{LEAD_WORKSPACE}} 워크스페이스)이 띄운 워커 {{NAME}}이다. 팀 킥오프 점검으로, 워커가 팀장에게 질문(ask)하면 팀장이 reply로 답하는 흐름을 확인한다. 보고는 한국어로 한다.

## 할 일
1. 프리앰블에 안내된 방법(orca orchestration ask)으로 팀장에게 정확히 1번 묻는다: "{{NAME}} ask/reply 점검입니다. 오늘의 팀 암호를 알려주세요."
2. 보낸 뒤 턴을 끝내고 기다린다. 답이 오면 Orca가 깨운다. 폴링하거나 다시 묻지 않는다.
3. 답을 받으면 worker_done으로 보고한다.

## 제약
- 파일 생성·수정, 커밋 금지. 질문은 1번만.

## 보고 (worker_done)
- 질문 message id, 받은 답 원문, ask receipt 또는 오류 요약
ask가 실패하면 오류 원문을 담아 보고한다. 작업 실패가 아니다.
