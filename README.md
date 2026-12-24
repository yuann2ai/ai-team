# Orca 오케스트레이터-워커 팀 운영 가이드 (Windows)

Windows 10/11 환경에서 **Orca (`1.4.312` 기준)**를 이용해 **팀장(Orchestrator) 1명 + 워커(Worker) 여러 명**으로 팀을 구성하고 운영하는 실전 가이드입니다.

> **이 저장소의 README가 팀 운영 기준 문서입니다.** 새 프로젝트에서 팀을 처음부터 잡을 때는 [TEAM-SETUP.md](TEAM-SETUP.md)의 순서와 [`templates/kickoff/`](templates/kickoff/) 지시서 템플릿을 사용하세요.

> 기존 가이드에서 실제 Orca CLI 동작과 달랐던 부분(`orca worktree create` vs `orca orchestration worker-start`, `gemini`/`antigravity` 에이전트 ID 구분 및 팀 워커 운영 기준, `claude` PATH 등록 방식)을 현재 PC 환경에 맞게 보완했습니다.

---

## 1. 권장 팀 구성 (현재 환경 기준)

| 역할 | 권장 `--agent` | 용도 |
| :--- | :--- | :--- |
| **팀장 (Orchestrator)** | `claude` (Claude Pro) | 요구사항 분해, 워커 스펙 작성, 충돌 없는 작업 경계 지정, 결과 취합 및 최종 검수 *(직접 코드 수정 최소화)* |
| **워커 (구현/리팩토링)** | `antigravity` 또는 `claude` | 독립 워크트리(`--worktree new-child`)에서 기능 구현 및 수정 |
| **워커 (테스트/리뷰)** | `antigravity` 또는 `copilot` | 테스트 코드 작성·실행, 변경 사항 검증 및 리뷰 |

- `orca orchestration worker-start --help`에 안내된 `--agent` ID 예시:
  `claude`, `codex`, `copilot`, `cursor`, `antigravity`, `dsh`, `muse`, `zcode`, `opencode`, `opencode2`
  *(이 목록은 예시이며, PC마다 설치·활성화된 ID가 다르므로 `orca agent installed --json`으로 직접 확인합니다. **Settings → Agents**에서 꺼 둔 에이전트는 목록에서 빠집니다. 예: 한 PC에서는 `claude`, `codex`, `antigravity`, `copilot`이 조회됩니다.)*
- **참고**: 이 팀에서 부르는 "Gemini 워커"(`gemini-1`~`4`)는 **`--agent antigravity`**로 띄우는 워커를 가리킵니다. 별개의 `--agent gemini`(Gemini CLI) ID는 이 팀에서 사용하지 않습니다.
- Codex 계정을 추가로 인증해 두었다면 `--agent codex`도 동일하게 워커로 혼합할 수 있습니다.

---

## 2. 1단계: Windows 사전 준비 및 PATH 확인

PowerShell을 열고 아래 명령어로 필수 도구와 로그인 상태를 점검합니다.

```powershell
git --version
orca --version
claude --version
claude auth status
```

### `claude` 명령이 터미널 `PATH`에 없을 때
Orca나 Claude Desktop만 설치한 경우 `claude.exe`는 아래 내부 경로에만 존재해 일반 터미널에서 `claude`가 인식되지 않을 수 있습니다.
- Orca 관리 런타임: `%APPDATA%\orca\agent-runtimes\claude\<버전>\claude.exe`
- Claude Desktop 내장: `%LOCALAPPDATA%\Claude-Data\...\claude-code\<버전>\...\claude.exe`

버전 폴더를 직접 `PATH`에 넣으면 업데이트 시 경로가 어긋날 수 있으므로, **`%USERPROFILE%\.local\bin\claude.cmd` 래퍼**를 두고 `%USERPROFILE%\.local\bin`을 사용자 `PATH`에 등록하는 방식을 권장합니다.

```powershell
$binDir = "$env:USERPROFILE\.local\bin"
New-Item -ItemType Directory -Force -Path $binDir | Out-Null

@'
@echo off
setlocal
for /f "delims=" %%D in ('dir /b /ad /o-d "%APPDATA%\orca\agent-runtimes\claude" 2^>nul') do (
  if exist "%APPDATA%\orca\agent-runtimes\claude\%%D\claude.exe" (
    "%APPDATA%\orca\agent-runtimes\claude\%%D\claude.exe" %*
    exit /b %ERRORLEVEL%
  )
)
echo claude.exe not found in %APPDATA%\orca\agent-runtimes\claude >&2
exit /b 1
'@ | Set-Content -Path "$binDir\claude.cmd" -Encoding ASCII

$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
$parts = if ($userPath) { $userPath -split ';' | Where-Object { $_ -ne '' } } else { @() }
if ($parts -notcontains $binDir) {
  [Environment]::SetEnvironmentVariable("Path", (($parts + $binDir) -join ';'), "User")
}
```

등록 후에는 **새 PowerShell 창**을 열어 `where.exe claude`와 `claude --version`이 정상 출력되는지 확인합니다.

### Windows 주의사항
- Windows 사용자 폴더 경로(`C:\Users\이름`)에 한글이나 공백이 있으면 일부 CLI 연동 시 문제가 생길 수 있으므로 영문 계정 경로를 권장합니다.

---

## 3. 2단계: Orca 설정 및 상태 점검

1. **Settings → Terminal**: 기본 셸을 `PowerShell`로 지정
2. **Settings → Agents**: `Refresh` 후 에이전트 인식 확인
3. **Settings → General → Orca CLI**: `orca` CLI 활성화 (에이전트가 터미널에서 `orca` 명령을 직접 호출할 수 있게 함)
4. **상태 확인**:
   ```powershell
   orca status --json
   orca worktree current --json
   ```
   - `claude`가 Orca에서 **시스템 기본값(`~/.claude`)**으로 연결된 경우, `orca account list --json`의 `result.claude`에는 `accounts`(관리 계정을 추가하지 않았다면 빈 배열), `activeAccountId`(`null`), `activeAccountIdsByRuntime`만 있습니다. 시스템 기본값을 쓰는지는 텍스트 출력 `orca account list`의 `system  System default (active)` 줄로 확인합니다 (`1.4.312` 기준. 이전 버전 설명의 `systemDefaultHome`·`systemDefaultEmail` 필드는 `result.claude`에 없음). `claude auth status`와 Orca 사용량 패널에서 정상 동작합니다.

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
- 팀장이 `orca orchestration worker-start --environment local --worktree new-child --name <이름> --agent <에이전트> --spec "..."`를 실행하면 각 워커가 독립 워크트리에서 동시에 작업합니다. *(Orca `1.4.301`에서도 `--name`을 생략하면 Orca가 워크트리 이름을 자동으로 정해 줍니다.)*
- 여러 줄 지시문을 넘길 때는 지시문을 파일로 작성한 뒤 `--spec` 대신 `--spec-file <경로>`로 넘기고, `orca orchestration reply` / `orca orchestration send`의 여러 줄 본문도 파일로 작성해 `--body-file <경로>`로 넘깁니다. heredoc(`<<`, `<<<`)은 셸이 멈출 수 있으므로 사용하지 마세요.
- Windows PowerShell에서는 `@`나 쉼표가 들어간 값을 따옴표로 감쌉니다: `orca orchestration send --to "@all" ...`, `orca orchestration check --types "worker_done,escalation"` (`send --help`, `check --help`의 Notes).
- 워커가 진행 중 팀장에게 질문(`ask`)을 보내면 팀장이 `orca orchestration reply --id <message_id> --body "..."`로 답변합니다.
- 주요 상태 조회 명령:
  ```powershell
  orca worktree ps
  orca orchestration task-list
  orca orchestration worker-list
  orca orchestration worker-show --dispatch <dispatch_id>   # autoReleaseAt·승인 대기(agentWait) 확인
  orca orchestration worker-read --dispatch <dispatch_id>
  ```
- 추가 운영·복구 명령:
  - 모델·추론 강도 지정: `orca orchestration worker-start ... --model <id> --effort <level>` (`orca agent models --agent <id> --json`으로 모델 ID 조회, `--effort`는 `--model`과 함께 사용)
  - 작업 중 워커에 즉시 개입: `orca orchestration send --to dispatch:<dispatch_id> --subject "..." --body "..." --interrupt`
  - 맥락 복구: `orca orchestration brief --dispatch <dispatch_id>`(전체 지시서 재조회), `orca orchestration inbox --terminal run:<run_id> --full`(팀장 메일함 이력 조회)
  - 워커가 권한 승인 대기(`worker-show`의 `agentWait`, 팀장에게 escalation)일 때: `orca orchestration deny --dispatch <dispatch_id> --prompt <approval_id> --reason "..."`로 거절하면 워커는 그 동작 없이 계속 진행합니다. 허용은 `orca orchestration approve`(같은 인자)인데, 사용자가 Orca 설정에서 "Let coordinators approve worker permission prompts"를 켠 경우에만 받아들여집니다. `approval_id`는 escalation 메시지에 있습니다.
  - 프로세스 종료 불명확 시 강제 격리: `orca orchestration worker-abandon --dispatch <dispatch_id>`(프로세스 조작 없이 Dispatch만 fence 처리)
- 하단 상태바에서 Claude / Antigravity / Copilot 사용량을 보며 잔여량에 따라 워커 에이전트를 분배합니다.

### 4) 결과 검수 및 정리
- 워커가 완료되면 각 워크트리의 Diff와 테스트 결과를 확인하고, 통과한 변경만 메인 작업 브랜치로 병합·커밋합니다.
- `--worktree current` 등 기존 워크트리 워커는 `--keep-open`을 주지 않으면 `worker_done` 수락 후 약 2분 뒤 자동 release가 예약됩니다(`autoReleaseAt`이 `worker-show`·`worker-list`에 표시되며, chat 워커도 동일하게 적용). 계속 열어두려면 `--keep-open` 또는 `orca orchestration worker-keep-open --dispatch <dispatch_id>`를 사용합니다. `new-child`/`new-top-level` 워커는 receipt에 `keepOpenByDefault`가 있을 때 열린 채 남습니다. 자동 해제 전에 더 빨리 닫거나 `worker-keep-open`을 해제하려면 `orca orchestration worker-release --dispatch <dispatch_id>`를 사용합니다.

---

## 5. Antigravity 계정 전환 (사용량 한도 대비)

### 계정 구조와 확인·전환 명령
- Orca에 Antigravity 계정을 여러 개 등록할 수 있지만 **활성 계정은 PC 전체에 하나**뿐이며, 다른 워크스페이스를 포함한 모든 `antigravity`(`agy`) 워커가 그 활성 계정을 함께 사용합니다. `orca orchestration worker-start`에는 계정을 고르는 옵션이 없습니다.
- **확인 및 전환 명령**:
  ```powershell
  # 활성 계정과 계정별 주간 사용량 확인
  # (result.antigravity.activeAccountId, result.rateLimits.antigravityAccounts[].rateLimits.weekly.usedPercent)
  orca account list --json

  # 여유 계정으로 전환 (이후 새로 뜨는 에이전트부터 적용)
  orca account select --agent antigravity --account <id|email|label>
  ```
- `--account`는 `orca account list`에 나오는 id, 이메일, 레이블을 받습니다. 같은 이메일로 등록된 계정이 여러 개면 이메일은 거부되므로 id를 줍니다. Claude·Codex 등과 달리 Antigravity에는 `system` 값이 없습니다 (`account select --help`).
- **계정 등록**: Antigravity 계정은 `orca account add`가 아니라 **Orca Settings → AI Provider Accounts**에서 현재 `agy` 로그인을 저장해 추가합니다 (`account add --help`). 계정을 추가하려면 `agy`에서 그 계정으로 로그인한 뒤 저장합니다.
- **계정을 등록하지 않은 상태**: `agy`로 로그인만 했으면 `result.antigravity.accounts`는 `[]`, `activeAccountId`는 `null`이고, 로그인 계정은 `result.antigravity.currentAccount.email`, 사용량은 `result.rateLimits.antigravity.weekly.usedPercent`(및 `buckets[]`)에 나옵니다. `rateLimits.antigravityAccounts`는 `[]`입니다. 전환할 계정이 없으므로 아래 자동 전환도 의미가 없습니다 (2026-12-17 `1.4.312` 실측).
- **주의 (2026-12-08 실측)**: 사용량 표시가 늦게 갱신됩니다. 화면에 `83%`로 보이던 계정이 실제로는 한도에 걸려 워커가 멈춘 사례(`"Individual quota reached"`)가 있어 전환 기준을 낮게(`70%`) 잡으며, 대기 계정의 사용량 수치는 몇 시간 전 값일 수 있습니다. 2026-12-17에도 주간 `66%`로 보이던 단일 계정이 다음 작업을 받자마자 `Individual quota reached`(초기화까지 약 93시간)로 멈췄습니다.

### 자동 전환 (`agy-account-rotate.ps1`)
- 이 저장소의 `<팀장 워크트리>\tools\agy-account-rotate.ps1`로 자동 전환을 수행합니다.
- **동작**: 활성 계정 사용량(`weekly`와 `buckets` 중 최댓값)이 `-Threshold` 이상이면, 기준 미만인 계정 중 **Pro 계정을 먼저**, 같은 등급이면 사용량이 가장 낮은 계정으로 전환하고 전환 여부를 다시 확인합니다. 초기화 시각(`resetsAt`)이 지난 한도는 0%로 봅니다. 후보가 없으면 전환하지 않고 경고(종료 코드 `2`)합니다.
- **Pro 계정은 90%** (2026-12-23): `%LOCALAPPDATA%\agy-rotate\plans.json`에 `{"<이메일>": "pro"}`로 적은 계정은 `-ProThreshold`(기본 `90`)를, 나머지는 `-Threshold`를 기준으로 씁니다. 파일이 없거나 깨졌으면 모든 계정에 `-Threshold`를 씁니다. Orca는 Antigravity 플랜 이름을 알려 주지 않으므로 등급을 바꾸면 이 파일을 직접 고칩니다.
- **옵션**: `-Threshold` (기본 `80`), `-ProThreshold` (기본 `90`), `-PlansPath`, `-DryRun`, `-LogPath` (기본 `%LOCALAPPDATA%\agy-rotate\rotate.log`)
- 운영 기준은 Windows 작업 스케줄러 작업 `"Orca agy account rotate"`를 10분마다 `-Threshold 70`으로 실행하는 것입니다. 원래 PC에는 등록되어 있지만 PC마다 따로 등록해야 하며, 등록 여부는 `Get-ScheduledTask -TaskName 'Orca agy account rotate'`로 확인합니다.
  ```powershell
  # 작업 스케줄러 등록 예시
  $script = '<스크립트 경로>'
  $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`" -Threshold 70"
  $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 10)
  $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
  Register-ScheduledTask -TaskName 'Orca agy account rotate' -Action $action -Trigger $trigger -Settings $settings

  # 자동 전환 스케줄러 끄기
  Unregister-ScheduledTask -TaskName 'Orca agy account rotate'
  ```

### 맥락 유지와 한도 초과 시 복구 순서
- **맥락**: 대기 중인 워커에 새 일을 줄 때 활성 계정이 바뀌어 있어도 이전 대화 맥락은 유지됐습니다(`gemini-2` 시험). 하지만 작업 도중 한도에 걸려 `worker-stop` 후 `--retry-of`로 다시 시작하면 지시서와 작업 공간 파일만 남고 대화 맥락은 사라지므로, 워커 지시서에 **"단계마다 커밋"**을 넣습니다.
- **한도에 걸렸을 때 복구 순서**:
  1. `orca account select --agent antigravity --account <id|email|label>`로 여유 계정 선택
  2. `orca orchestration worker-stop --dispatch <id>`
  3. Task 상태가 아직 `failed`가 아니면 `orca orchestration task-update --id <task_id> --status failed` 실행 (`--retry-of`는 `failed` 상태의 Task만 `--task`로 지정 가능)
  4. `orca orchestration worker-start --environment local --task <task_id> --retry-of <dispatch_id>` *(같은 에이전트 재시도 시 `--agent` 생략 가능)*

---

## 6. 자주 겪는 문제 해결 (Troubleshooting)

- **새 터미널에서 `claude`가 안 뜰 때**:
  - `PATH` 변경 전 열린 터미널은 이전 환경변수를 유지하므로 **Orca 또는 터미널을 새로 열어** 확인하세요.
  - `where.exe claude` 실행 시 `%USERPROFILE%\.local\bin\claude.cmd`가 나와야 합니다.
- **새 워크트리에 `.env`나 `node_modules`가 없을 때**:
  - Git Worktree는 추적되지 않은(`.gitignore`) 파일을 복사하지 않습니다. **Settings → Repository → Hooks**에 워크트리 생성 후 `.env` 복사나 패키지 설치 명령이 자동 실행되도록 등록해 두면 매번 수동 세팅할 필요가 없습니다.
- **새 워크트리 생성 시 저장소 setup 훅이 실패할 때 (`--setup`)**:
  - 새 워크트리(`new-child`, `new-top-level`)는 `--setup`을 생략하면, 프로젝트 설정에서 setup을 꺼 두지 않은 한 저장소 setup 훅이 자동으로 실행됩니다.
  - 훅이 실패하는 저장소(예: `pnpm` 미설치 환경인데 훅이 `pnpm install`을 실행)에서는 `orca orchestration worker-start`에 `--setup skip`을 전달합니다.
  - `--setup run|skip|inherit`는 새 워크트리에만 사용할 수 있으며 `current` 등 기존 워크트리에서는 거부됩니다.
- **PowerShell에서 `npm.ps1`, `gemini.ps1` 등 `.ps1` 래퍼 실행이 막힐 때**:
  - PowerShell 실행 정책이 `Undefined`이면 `npm.ps1`, `gemini.ps1` 같은 `.ps1` 래퍼 실행이 차단됩니다.
  - `npm.cmd`처럼 `.cmd`를 직접 호출하거나, 사용자가 판단해서 `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`로 풀 수 있습니다.
- **`new-child` 워크트리 생성이 안 될 때**:
  - 빈 저장소(커밋 0개)에서는 분기할 `HEAD`가 없으므로 먼저 초기 커밋을 하나 만들어 두어야 합니다.
- **`new-child` 워커 워크트리에 팀장 브랜치의 파일이 없을 때**:
  - 증상: 팀장이 자기 브랜치(예: `yuann/oche-lab`)에 스캐폴드·계약 파일을 커밋한 뒤 `--worktree new-child`로 워커를 띄웠는데, 워커가 "작업 트리에 `CONTRACT.md`/`package.json` 등이 없다"고 `ask`로 질문해 옵니다.
  - 원인: `new-child`는 이름과 달리 **팀장 워크트리의 `HEAD`가 아니라 저장소 기본 브랜치(`master`/`main`)에서 분기**합니다. 팀장 브랜치에만 있는 커밋은 워커 브랜치에 포함되지 않습니다. (Orca `1.4.296`에서 확인. `1.4.301`에서는 처음부터 `--base-branch`를 지정해 운영했으므로 지정하지 않았을 때의 동작은 다시 확인하지 않았습니다.)
  - 예방: 워커를 띄울 때 분기 기준을 명시합니다.
    ```powershell
    orca orchestration worker-start --environment local --worktree new-child --name <이름> `
      --base-branch <팀장 브랜치> --agent antigravity --spec-file <스펙 파일>
    ```
  - 이미 띄웠다면: 워커에게 작업 전 `git merge --ff-only <팀장 브랜치>`를 실행하라고 답변(`orca orchestration reply`)합니다. 워커 브랜치가 아직 기본 브랜치 그대로이면 fast-forward만 일어나므로 이력이 깨지지 않습니다.
  - 확인: `git -C <워커 워크트리 경로> merge-base --is-ancestor <팀장 커밋> HEAD`가 성공(종료코드 0)하면 정상입니다.
