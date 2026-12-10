[킥오프] {{NAME}}: 워크트리 격리 확인

너는 팀장(Claude, {{LEAD_WORKSPACE}} 워크스페이스)이 띄운 워커 {{NAME}}이다. 팀 킥오프 점검으로, 워커가 독립 child 워크트리에서 작업한다는 전제를 확인한다. 보고는 한국어로 한다.

## 대상
- 너의 워크트리
- 부모(팀장) 워크트리, 읽기 전용: {{LEAD_PATH}}

## 할 일
1. 너의 워크트리에서: git rev-parse --show-toplevel, git branch --show-current, git log --oneline -n 3, git worktree list
2. 워크트리 루트에 isolation-probe-{{NAME}}.txt 를 만든다(내용: probe).
3. git status --short 에서 이 파일이 ?? 로 보이는지 확인한다.
4. git -C {{LEAD_PATH}} status --short 에서 이 파일이 보이지 않는지 확인한다.
5. probe 파일을 지우고 git status --short 가 깨끗한지 확인한다.

## 제약
- 만들고 지울 수 있는 파일은 probe 파일 하나뿐이고, 끝날 때 반드시 지워져 있어야 한다.
- 커밋, 브랜치 생성, stash 금지. 부모 워크트리에는 읽기 전용 git 명령만 쓴다.

## 보고 (worker_done)
- 격리 판정 PASS/FAIL, 단계별 핵심 출력, 너의 워크트리 경로와 브랜치
FAIL도 점검 결과다. 작업 실패가 아니다.
