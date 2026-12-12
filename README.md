# Orca 오케스트레이터-워커 팀 운영 가이드 (macOS)

macOS에서 **Orca (`1.4.306` 기준)**를 이용해 **팀장(Orchestrator) 1명 + 워커(Worker) 여러 명**으로 팀을 구성하고 운영하는 실전 가이드입니다. 원래 Windows 기준으로 작성된 문서를 macOS(zsh)용으로 옮겼습니다.

> **이 저장소의 README가 팀 운영 기준 문서입니다.** 새 프로젝트에서 팀을 처음부터 잡을 때는 [TEAM-SETUP.md](TEAM-SETUP.md)의 순서와 [`templates/kickoff/`](templates/kickoff/) 지시서 템플릿을 사용하세요.

> Windows 전용 부분(PowerShell, `C:\Users\...` 경로, Windows 작업 스케줄러, `.ps1` 스크립트)은 macOS 대응 방법으로 바꿨습니다. 계정 자동 전환은 맥용 Python 스크립트와 LaunchAgent로 옮겼습니다 (5절).

---

## 1. 권장 팀 구성 (현재 환경 기준)

| 역할 | 권장 `--agent` | 용도 |
| :--- | :--- | :--- |
| **팀장 (Orchestrator)** | `claude` (Claude Pro) | 요구사항 분해, 워커 스펙 작성, 충돌 없는 작업 경계 지정, 결과 취합 및 최종 검수 *(직접 코드 수정 최소화)* |
| **워커 (구현/리팩토링)** | `antigravity` 또는 `claude` | 독립 워크트리(`--worktree new-child`)에서 기능 구현 및 수정 |
| **워커 (테스트/리뷰)** | `antigravity` 또는 `copilot` | 테스트 코드 작성·실행, 변경 사항 검증 및 리뷰 |

- `orca orchestration worker-start --help`에 안내된 `--agent` ID 예시:
  `claude`, `codex`, `copilot`, `cursor`, `antigravity`, `dsh`, `muse`, `zcode`, `opencode`, `opencode2`
  *(이 목록은 예시입니다. 실제 사용 가능한 ID는 `"$ORCA" agent installed --json`으로 확인하고(`ORCA` 변수는 2절 참고), **Settings → Agents**에서 꺼 둔 에이전트는 목록에서 빠집니다.)*
- **확인 (이 Mac, 2026-12-12)**: `"$ORCA" agent installed --json`에는 `claude`(기본), `gemini`, `antigravity`가 나옵니다. 따라서 `--agent antigravity` 워커를 바로 띄울 수 있습니다. 설치 목록은 PC와 설정에 따라 달라질 수 있으므로 워커를 띄우기 전에 다시 확인합니다.
- **참고**: 이 팀에서 부르는 "Gemini 워커"(`gemini-1`~`4`)는 **`--agent antigravity`**로 띄우는 워커를 가리킵니다. 별개의 `--agent gemini`(Gemini CLI) ID는 이 팀에서 사용하지 않습니다.

---

## 2. 1단계: macOS 사전 준비 및 PATH 확인

터미널(zsh)을 열고 아래 명령으로 필수 도구와 로그인 상태를 점검합니다.

```zsh
git --version
ORCA="${ORCA_CLI_COMMAND:-orca}"   # Orca 앱 안의 CLI 경로. 에이전트 터미널에서는 ORCA_CLI_COMMAND가 설정되어 있음
"$ORCA" --version
claude --version
claude auth status
```

### `claude` 명령이 터미널 `PATH`에 없을 때
Orca만 설치한 경우 `claude` 실행 파일은 아래 경로에만 있어 일반 터미널에서 `claude`가 인식되지 않을 수 있습니다.
- Orca 관리 런타임: `~/Library/Application Support/orca/agent-runtimes/claude/<버전>/claude`

버전 폴더를 직접 `PATH`에 넣으면 업데이트 시 경로가 어긋날 수 있으므로, **`~/.local/bin/claude` 래퍼 스크립트**를 두고 `~/.local/bin`을 `PATH`에 넣는 방식을 권장합니다.

```zsh
mkdir -p ~/.local/bin
cat > ~/.local/bin/claude <<'EOF'
#!/bin/zsh
base="$HOME/Library/Application Support/orca/agent-runtimes/claude"
ver=$(ls -1 "$base" 2>/dev/null | sort -V | tail -1)
if [[ -n "$ver" && -x "$base/$ver/claude" ]]; then
  exec "$base/$ver/claude" "$@"
fi
echo "claude binary not found in $base" >&2
exit 1
EOF
chmod +x ~/.local/bin/claude

# ~/.zshrc 에 PATH 추가 (이미 있으면 생략)
grep -q 'HOME/.local/bin' ~/.zshrc 2>/dev/null || echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
```

등록 후에는 **새 터미널 창**을 열어 `which claude`와 `claude --version`이 정상 출력되는지 확인합니다.

### macOS 주의사항
- 사용자 폴더 경로나 저장소 경로에 공백이 있으면 일부 CLI 연동에서 문제가 생길 수 있으므로 가능하면 공백 없는 경로를 씁니다.
- Orca 안에서 실행되는 에이전트 터미널은 `ORCA_CLI_COMMAND`, `ORCA_AGENT_SESSION_ID` 같은 환경 변수를 받습니다. 이 값이 있으면 `orca` 대신 그 경로를 쓰는 것이 안전합니다.

---

## 3. 2단계: Orca 설정 및 상태 점검

1. **Settings → Terminal**: 기본 셸을 `zsh`로 지정
2. **Settings → Agents**: `Refresh` 후 에이전트 인식 확인
3. **Settings → General → Orca CLI**: `orca` CLI 활성화 (에이전트가 터미널에서 `orca` 명령을 직접 호출할 수 있게 함)
4. **상태 확인**:
   ```zsh
   "$ORCA" status --json
   "$ORCA" worktree current --json
   ```
   - `claude`가 Orca에서 **시스템 기본값(`~/.claude`)**으로 연결된 경우, `"$ORCA" account list --json`에서는 `result.claude.activeAccountId`가 `null`이고 `result.claude.accounts` 배열이 비어 있습니다(별도 관리 계정을 추가하지 않은 경우). 이 PC의 `result.claude` 객체에는 `accounts`, `activeAccountId`, `activeAccountIdsByRuntime`만 있고 `systemDefaultHome`·`systemDefaultEmail` 키는 노출되지 않습니다. `claude auth status`와 Orca 사용량 패널에서 정상 동작합니다.

---

## 4. 3단계: 오케스트레이터-워커 팀 실전 운영 흐름

### 핵심 구분: `worker-start` vs `worktree create`
- **팀장이 워커에게 일을 시키고 결과를 보고받아 취합해야 할 때**:
  반드시 **`/orchestration`** 또는 **`orca orchestration worker-start`**를 사용합니다.
  이렇게 실행해야 워커의 질문(`ask`)과 완료 보고(`worker_done`)가 발생했을 때 팀장 에이전트가 자동으로 깨어나 결과를 수신합니다.
- **결과를 보고받지 않고 별도 채팅/워크트리를 넘기기만 할 때(Handoff)**:
  `orca worktree create`를 사용합니다.

### 1) 팀장(Orchestrator) 워크트리 열기
- 작업 저장소를 Orca에 등록하고 메인 작업용 워크트리(예: `yuann/oche-lab`)를 연 뒤, 에이전트로 **`Claude`**를 선택합니다.
- *(참고: 새 워크트리에서 `--worktree new-child`로 브랜치를 분기하려면 해당 워크트리에 최소 1개 이상의 Git 커밋이 있어야 합니다. 또한 `new-child`는 기본 브랜치에서 분기하므로, 팀장 브랜치의 커밋을 워커에게 넘기려면 `--base-branch <팀장 브랜치>`를 함께 지정하세요 — 6장 참고.)*

### 2) 팀장에게 작업 분배 지시 (프롬프트 예시)
팀장(Claude) 채팅창에 아래와 같이 지시합니다.

```text
/orchestration

결제 모듈의 세금 계산 버그를 수정해야 해.
너는 직접 코드를 수정하지 말고, 아래 두 작업을 독립 child 워크트리(--worktree new-child)로
orca orchestration worker-start를 사용해 병렬 실행해 줘.

1. tax-logic (--agent antigravity 또는 claude):
   - 세금 계산 로직 버그 수정 및 관련 단위 테스트 통과 확인
2. tax-tests (--agent antigravity 또는 copilot):
   - 회귀 테스트 케이스 추가 및 엣지 케이스 검증

각 워커가 완료 보고(worker_done)를 보내면 결과를 취합해서 변경 요약과 검증 결과를 보고해 줘.
```

### 3) 병렬 모니터링 및 응답
- 팀장이 `"$ORCA" orchestration worker-start --environment local --repo path:<팀장 워크트리 경로> --worktree new-child --name <이름> --agent <에이전트> --spec "..."`를 실행하면 각 워커가 독립 워크트리에서 동시에 작업합니다. *(Orca `1.4.306`에서도 `--name`을 생략하면 Orca가 워크트리 이름을 자동으로 정해 줍니다.)* `--repo`는 세션이 폴더 프로젝트(예: `~`)에서 시작됐을 때 필요합니다 (6절 참고).
- 여러 줄 지시문을 넘길 때는 지시문을 파일로 작성한 뒤 `--spec` 대신 `--spec-file <경로|->`로 넘기고, `orca orchestration reply` / `orca orchestration send`의 여러 줄 본문도 파일로 작성해 `--body-file <경로|->`로 넘깁니다(`-`는 stdin). heredoc(`<<`, `<<<`)은 셸이 멈출 수 있으므로 사용하지 마세요.
- 워커가 진행 중 팀장에게 질문(`ask`)을 보내면 팀장이 `"$ORCA" orchestration reply --id <message_id> --body "..."`로 답변합니다.
- 주요 상태 조회 명령:
  ```zsh
  "$ORCA" worktree ps
  "$ORCA" orchestration task-list
  "$ORCA" orchestration worker-list
  "$ORCA" orchestration worker-show --dispatch <dispatch_id>   # autoReleaseAt·승인 대기(agentWait) 확인
  "$ORCA" orchestration worker-read --dispatch <dispatch_id>
  ```
- 추가 운영·복구 명령:
  - 모델·추론 강도 지정: `worker-start ... --model <id> --effort <level>` (`"$ORCA" agent models --agent <id> --json`으로 모델 ID 조회, `--effort`는 `--model`과 함께 사용)
  - 작업 중 워커에 즉시 개입: `"$ORCA" orchestration send --to dispatch:<dispatch_id> --subject "..." --body "..." --interrupt`
  - 맥락 복구: `"$ORCA" orchestration brief --dispatch <dispatch_id>`(전체 지시서 재조회), `"$ORCA" orchestration inbox --terminal run:<run_id> --full`(팀장 메일함 이력 조회)
  - 프로세스 종료 불명확 시 강제 격리: `"$ORCA" orchestration worker-abandon --dispatch <dispatch_id>`(프로세스 조작 없이 Dispatch만 fence 처리)
  - 워커가 권한 승인을 기다리면(`agentWait`) 사유와 함께 거절해 워커가 계속 진행하게 합니다: `"$ORCA" orchestration deny --dispatch <dispatch_id> --prompt <approval_id> --reason "<사유>"`. 승인은 사용자가 허용한 경우에만 합니다.
  - 메시지 전달 방식: 기본값 `--delivery queue`는 워커의 현재 턴 뒤에 쌓입니다. `--delivery immediate`는 바쁘거나(busy) 보류(held)되었거나 이미 끝난 로컬 워커에는 즉시 거부합니다. 현재 턴을 멈추고 넣으려면 `--interrupt`를 씁니다.
  - 워커의 진행 메모는 `"$ORCA" orchestration task-update --note "<내용>"`(긴 글은 `--note-file <path|->`)로 남깁니다. 상태 변경(`--status`)과 다릅니다.
- Orca 하단 상태바에서 Claude / Antigravity / Copilot 사용량을 보며 잔여량에 따라 워커 에이전트를 분배합니다.

### 4) 결과 검수 및 정리
- 워커가 완료되면 각 워크트리의 Diff와 테스트 결과를 확인하고, 통과한 변경만 메인 작업 브랜치로 병합·커밋합니다.
- `--worktree current` 등 기존 워크트리 워커는 `--keep-open`을 주지 않으면 `worker_done` 수락 후 약 2분 뒤 자동 release가 예약됩니다(`autoReleaseAt`이 `worker-show`·`worker-list`에 표시되며, chat 워커도 동일하게 적용). 계속 열어두려면 `--keep-open` 또는 `"$ORCA" orchestration worker-keep-open --dispatch <dispatch_id>`를 사용합니다. `worker-keep-open`은 보고 전의 실행 중(active) 워커에도 쓸 수 있습니다. `new-child`/`new-top-level` 워커는 receipt에 `keepOpenByDefault`가 있을 때만 열린 채 남고, 없으면 `--keep-open`을 주지 않은 한 같은 방식으로 자동 release됩니다. 자동 해제 전에 더 빨리 닫거나 `worker-keep-open`을 해제하려면 `"$ORCA" orchestration worker-release --dispatch <dispatch_id>`를 사용합니다.

---

## 5. Antigravity 계정 전환 (사용량 한도 대비)

### 계정 구조와 확인·전환 명령
- Orca에 Antigravity 계정을 여러 개 등록할 수 있지만 **활성 계정은 맥 전체에 하나**뿐이며, 다른 워크스페이스를 포함한 모든 `antigravity`(`agy`) 워커가 그 활성 계정을 함께 사용합니다. `worker-start`에는 계정을 고르는 옵션이 없습니다.
- Antigravity 계정은 `"$ORCA" account add`로 추가할 수 없습니다(지원 제공자: `claude`·`codex`·`opencode`·`devin`). Orca 설정 → AI Provider Accounts에서 현재 `agy` 로그인을 저장해야 합니다. 저장 후 `account list`에 나타나며, 새 계정이 추가되면 Orca가 그 계정을 활성으로 바꿉니다.
- **확인 및 전환 명령**:
  ```zsh
  # 활성 계정과 계정별 주간 사용량 확인
  # (result.antigravity.activeAccountId, result.rateLimits.antigravityAccounts[].rateLimits.weekly.usedPercent)
  "$ORCA" account list --json

  # 여유 계정으로 전환 (이후 새로 뜨는 에이전트부터 적용)
  "$ORCA" account select --agent antigravity --account <id|email|label>
  ```
  - `--account`에는 `id`, `email`, `label` 중 하나를 씁니다. 같은 이메일이 여러 계정에 있으면 거부되므로 `id`를 씁니다. Antigravity는 `system`(시스템 기본값)을 지원하지 않습니다.
- **주의 (2026-12-08 실측, Windows PC)**: 사용량 표시가 늦게 갱신됩니다. 화면에 `83%`로 보이던 계정이 실제로는 한도에 걸려 워커가 멈춘 사례(`"Individual quota reached"`)가 있어 전환 기준을 낮게(`70%`) 잡으며, 대기 계정의 사용량 수치는 몇 시간 전 값일 수 있습니다.

### 자동 전환 (macOS: `tools/agy-account-rotate.py` + LaunchAgent)
- 맥용 스크립트는 `tools/agy-account-rotate.py`(Python 3, 표준 라이브러리만 사용)입니다. Windows 원본 `agy-account-rotate.ps1`과 같은 동작·로그 형식·종료 코드(0/1/2)를 따릅니다.
- **launchd는 `~/Downloads` 안의 파일을 읽지 못합니다**(macOS 파일 접근 보호, `Operation not permitted`). 그래서 등록용 사본을 `~/Library/Application Support/agy-rotate/agy-account-rotate.py`에 두고 plist가 그 사본을 실행합니다. 저장소 스크립트를 고치면 이 사본도 다시 복사해야 합니다.
- 등록: `~/Library/LaunchAgents/com.orca.agy-account-rotate.plist` (`StartInterval` 600초, `--threshold 70`). 확인: `launchctl print gui/$(id -u)/com.orca.agy-account-rotate`, 로그: `~/Library/Application Support/agy-rotate/rotate.log`.
- 드라이런 시험: `python3 -I tools/agy-account-rotate.py --dry-run --threshold 70 --log-path "$TMPDIR/test.log"`.
- 2026-12-12 등록 완료. 계정이 하나뿐이라 실제 전환은 일어나지 않고 `decision=ok`만 남습니다.
- **동작 (원본 스크립트 기준)**: 활성 계정 사용량(`weekly`와 `buckets` 중 최댓값)이 임계값(`--threshold`) 이상이면, 기준 미만인 계정 중 가장 낮은 계정으로 전환하고 전환 여부를 다시 확인합니다. 후보가 없으면 전환하지 않고 경고(종료 코드 `2`)합니다.
- macOS에서 같은 주기로 돌리려면 `launchd`(LaunchAgent)를 쓸 수 있습니다. 전환은 계정 설정을 바꾸므로 **등록 전에 사용자 확인을 받습니다.**

### 맥락 유지와 한도 초과 시 복구 순서
- **맥락**: 대기 중인 워커에 새 일을 줄 때 활성 계정이 바뀌어 있어도 이전 대화 맥락은 유지됐습니다(`gemini-2` 시험). 하지만 작업 도중 한도에 걸려 `worker-stop` 후 `--retry-of`로 다시 시작하면 지시서와 작업 공간 파일만 남고 대화 맥락은 사라지므로, 워커 지시서에 **"단계마다 커밋"**을 넣습니다.
- **한도에 걸렸을 때 복구 순서**:
  1. `"$ORCA" account select --agent antigravity --account <id|email|label>`로 여유 계정 선택
  2. `"$ORCA" orchestration worker-stop --dispatch <id>`
  3. Task 상태가 아직 `failed`가 아니면 `"$ORCA" orchestration task-update --id <task_id> --status failed` 실행 (`--retry-of`는 `failed` 상태의 Task만 `--task`로 지정 가능)
  4. `"$ORCA" orchestration worker-start --environment local --task <task_id> --retry-of <dispatch_id>` *(같은 에이전트 재시도 시 `--agent` 생략 가능)*
  - `--model`과 `--effort`를 둘 다 생략하면, 재시도 대상이 지원하는 경우 원래 값을 함께 이어받습니다.

---

## 6. 자주 겪는 문제 해결 (Troubleshooting)

- **새 터미널에서 `claude`가 안 뜰 때**:
  - `PATH` 변경 전 열린 터미널은 이전 환경변수를 유지하므로 **Orca 또는 터미널을 새로 열어** 확인하세요.
  - `which claude`가 `~/.local/bin/claude`를 가리켜야 합니다.
- **새 워크트리에 `.env`나 `node_modules`가 없을 때**:
  - Git Worktree는 추적되지 않은(`.gitignore`) 파일을 복사하지 않습니다. **Settings → Repository → Hooks**에 워크트리 생성 후 `.env` 복사나 패키지 설치 명령이 자동 실행되도록 등록해 두면 매번 수동 세팅할 필요가 없습니다.
- **`Folder projects cannot create orchestration worktrees`로 워커 시작이 실패할 때**:
  - 팀장 세션이 폴더 프로젝트(예: `~`, `/Users/<이름>`)에서 시작되면 `worker-start`가 저장소를 고르지 못합니다.
  - 해결: `--repo path:<팀장 워크트리 경로>`(또는 `--repo id:<repo-id>`)를 명시합니다. `orca repo list --json`에서 id를 확인할 수 있습니다.
- **Antigravity 워커가 `isn't signed in`으로 실패할 때**:
  - 맥 터미널에서 `agy`를 실행해 로그인한 뒤 워커를 다시 시작합니다. 이 로그인은 에이전트가 대신할 수 없습니다.
  - 실패한 dispatch는 `"$ORCA" orchestration worker-release --dispatch <id>`로 닫습니다. 실패 워커의 워크트리는 릴리스 때 함께 정리됩니다.
- **새 워크트리 생성 시 저장소 setup 훅이 실패할 때 (`--setup`)**:
  - 새 워크트리(`new-child`, `new-top-level`)는 `--setup`을 생략하면, 프로젝트 설정에서 setup을 꺼 두지 않은 한 저장소 setup 훅이 자동으로 실행됩니다.
  - 훅이 실패하는 저장소(예: `pnpm` 미설치 환경인데 훅이 `pnpm install`을 실행)에서는 `worker-start`에 `--setup skip`을 전달합니다.
  - `--setup run|skip|inherit`는 새 워크트리에만 사용할 수 있으며 `current` 등 기존 워크트리에서는 거부됩니다.
- **`new-child` 워크트리 생성이 안 될 때**:
  - 빈 저장소(커밋 0개)에서는 분기할 `HEAD`가 없으므로 먼저 초기 커밋을 하나 만들어 두어야 합니다.
- **`new-child` 워커 워크트리에 팀장 브랜치의 파일이 없을 때**:
  - 증상: 팀장이 자기 브랜치(예: `yuann/oche-lab`)에 스캐폴드·계약 파일을 커밋한 뒤 `--worktree new-child`로 워커를 띄웠는데, 워커가 "작업 트리에 `CONTRACT.md`/`package.json` 등이 없다"고 `ask`로 질문해 옵니다.
  - 원인: `new-child`는 이름과 달리 **팀장 워크트리의 `HEAD`가 아니라 저장소 기본 브랜치(`master`/`main`)에서 분기**합니다. 팀장 브랜치에만 있는 커밋은 워커 브랜치에 포함되지 않습니다. (Orca `1.4.296`에서 확인. `1.4.301`에서는 처음부터 `--base-branch`를 지정해 운영했으므로 지정하지 않았을 때의 동작은 다시 확인하지 않았습니다.)
  - 예방: 워커를 띄울 때 분기 기준을 명시합니다.
    ```zsh
    "$ORCA" orchestration worker-start --environment local --worktree new-child --name <이름> \
      --base-branch <팀장 브랜치> --agent antigravity --spec-file <스펙 파일>
    ```
  - 이미 띄웠다면: 워커에게 작업 전 `git merge --ff-only <팀장 브랜치>`를 실행하라고 답변(`orca orchestration reply`)합니다. 워커 브랜치가 아직 기본 브랜치 그대로이면 fast-forward만 일어나므로 이력이 깨지지 않습니다.
  - 확인: `git -C <워커 워크트리 경로> merge-base --is-ancestor <팀장 커밋> HEAD`가 성공(종료코드 0)하면 정상입니다.
