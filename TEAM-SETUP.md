# AI 팀 셋업 플레이북 (팀장 Claude + Gemini 워커 4명)

새 프로젝트에서 이 팀 구조를 처음부터 다시 잡을 때 따라 하는 순서입니다. 명령과 개념 설명은 [README.md](README.md)가 기준이고, 이 문서는 **순서·복사해 쓸 명령·실제로 겪은 함정**만 모았습니다.

- 팀장: `claude` (Orca 워크스페이스 하나, 직접 코드 수정은 최소화)
- 워커: `antigravity` 4명 (`gemini-1` ~ `gemini-4`, 각자 child 워크트리)
- 킥오프 지시서 템플릿: [`templates/kickoff/`](templates/kickoff/)
- 계정 자동 전환: [`tools/agy-account-rotate.ps1`](tools/agy-account-rotate.ps1) (README 5절)

---

## 1. 사전 점검 (README 2·3절)

```powershell
git --version; orca --version; claude --version; claude auth status; where.exe claude
orca status --json            # result.app.running, runtime.state = ready
orca agent installed --json   # antigravity 가 목록에 있어야 함
```

- 2026-12-10 다른 PC(Orca `1.4.301`)에서도 위 점검이 그대로 통과했습니다. 그 PC의 `orca agent installed` 결과는 `claude`, `codex`, `antigravity`, `copilot`이었습니다. 목록은 PC마다 다르므로 `antigravity`가 있는지만 확인하면 됩니다.
- 이 팀의 "Gemini 워커"는 `--agent antigravity`입니다. 목록에 `gemini`(Gemini CLI)가 없어도 상관없습니다.
- 목록에 `antigravity`가 없으면 `agy` CLI를 설치합니다: `winget install --id Google.AntigravityCLI -e`. winget에는 비슷한 이름의 `Google.Antigravity`, `Google.AntigravityIDE`도 있지만 Orca 워커에 필요한 것은 CLI입니다. 설치 직후 PATH가 바뀌므로 새 터미널에서 `agy --version`을 확인합니다. 2026-12-17 hp-yuann PC에서 `1.5.32`를 설치했고, Orca를 다시 시작하지 않아도 `orca agent installed`에 바로 `antigravity`가 나왔습니다.
- `where.exe claude`가 README 설명과 달리 npm의 `claude.cmd`나 `.local\bin\claude.exe`를 먼저 보여 줘도 `claude --version`이 나오면 통과입니다 (2026-12-10 omen_yuann PC).
- `claude`가 아예 없으면 README 2절의 `claude.cmd` 래퍼를 등록합니다. 2026-12-17 hp-yuann PC에서는 Orca 런타임 폴더에 `2.1.341`과 더 새 버전이 함께 있었고, 래퍼는 가장 최근 폴더를 골라 `2.1.348`을 실행했습니다. 등록 직후 띄운 워커에서도 `where.exe claude`가 래퍼를 가리켰습니다.
- node가 없어도 이 저장소(문서·PowerShell만, setup 훅 비어 있음)의 팀 운영에는 지장이 없습니다. 킥오프 gemini-1 기준의 "node 정상"만 빠지므로 조건부 통과로 봅니다 (2026-12-17 hp-yuann PC). Node 기반 프로젝트를 맡길 때 설치합니다.

## 2. 저장소 준비

1. **GitHub 저장소 생성** — 소유 계정을 기억해 둡니다(예: `yuann2ai`). 공개(PUBLIC)라면 README의 로컬 경로·운영 방식이 공개된다는 점을 확인합니다.
2. **로컬 저장소 + 초기 커밋** — `new-child` 워커는 커밋이 최소 1개 있어야 분기할 수 있습니다.
3. **Orca에 저장소 등록 → 팀장 워크트리 생성 → 에이전트 Claude 선택.**
4. **setup 훅 확인** — 훅이 이 PC에서 실패하면 워커 시작 때마다 실패 터미널이 남습니다.
   ```powershell
   orca repo list --json   # 해당 repo 의 hookSettings.scripts.setup
   ```
   - 예: 훅이 `pnpm install`인데 pnpm 미설치·`package.json` 없음 → 훅을 비우거나 워커를 `--setup skip`으로 시작.

### 2-A. 이 저장소를 다른 PC에 그대로 재현할 때

이 저장소는 **독립 저장소로 받아서 Orca에 따로 등록**합니다. 다른 프로젝트들과 같이 쓰는 저장소에 브랜치 하나로 끼워 넣지 않습니다.

```powershell
git clone https://<소유계정>@github.com/<소유계정>/ai-team.git C:\Users\<사용자>\orca\projects\ai-team
orca repo add --path C:\Users\<사용자>\orca\projects\ai-team --json   # hookSettings.scripts.setup 이 비어 있는지 확인
```

- zip을 받을 필요는 없습니다. `git clone`이면 `main`이 `origin/main`을 추적하는 상태로 바로 시작됩니다. zip은 원격 연결·추적이 없는 파일 묶음일 뿐입니다.
- **공용 저장소에 브랜치로 넣으면 생긴 문제 (2026-12-10 실제로 겪음)**:
  - 그 저장소의 setup 훅(`pnpm install`)을 그대로 물려받아 워커마다 `--setup skip`이 필요했습니다.
  - 기본 브랜치가 `master`라서 `--base-branch`를 빠뜨리면 워커가 엉뚱한 코드에서 시작합니다.
  - 원격이 여러 개라 잘못된 원격(`movie-lab`)으로 push할 위험이 있었습니다.
  - 그 브랜치를 `main`으로 이름만 바꾸면 Orca가 그것을 기본 브랜치로 보고, 다른 프로젝트 워커가 ai-team 코드에서 출발할 수 있습니다 (시험해 보지는 않았음).
- 예전 방식으로 등록했던 공용 저장소(예: `claude_pjt`, 훅 `pnpm install`)가 Orca에 남아 있어도, 같은 GitHub 원격을 가리킬 뿐 새로 등록한 저장소의 워커에는 영향이 없습니다. 킥오프 gemini-1이 "같은 원격의 다른 저장소 훅은 실패한다"고 보고할 수 있으니 혼동하지 않습니다. 더 쓰지 않으면 Orca에서 지워도 됩니다.
- 받은 뒤 Orca에서 이 저장소에 팀장 워크트리를 만들고 Claude를 고릅니다 (위 3번). 새 세션은 그 팀장 워크트리에서 엽니다.
- **Orca에 빈 저장소를 먼저 만들어 둔 경우 (2026-12-17 hp-yuann PC)**: 기본 브랜치 `master`에 파일 없는 초기 커밋만 있고 원격이 없는 상태에서, 팀장 워크트리에 원격을 붙여 `main`을 받았습니다. 잃을 파일이 없을 때만 씁니다.
  ```powershell
  git remote add origin https://<소유계정>@github.com/<소유계정>/ai-team.git
  git fetch origin
  git reset --hard origin/main      # 팀장 브랜치에 빈 초기 커밋만 있을 때만
  git branch -u origin/main
  ```
  이 경우 기본 브랜치는 빈 `master`로 남으므로 `--base-branch <팀장 브랜치>`를 빠뜨리면 워커가 빈 트리에서 시작합니다.

## 3. 팀장에게 첫 지시

팀장(Claude) 채팅에 README 경로를 붙여 이렇게 말하면 됩니다.

```text
@<팀장 워크트리>\README.md 넌 이제 팀장이야. Gemini 워커 4명(--agent antigravity)과 팀을 이끌어.
TEAM-SETUP.md 순서대로 킥오프 점검부터 진행해 줘.
```

## 4. 워커 4명 병렬 시작 (킥오프 점검)

템플릿의 `{{NAME}}`, `{{LEAD_WORKSPACE}}`, `{{LEAD_PATH}}`를 채워 지시서를 만들고, 4명을 한 번에 시작합니다. 팀장 워크트리에서 실행합니다.

```powershell
$orca = if ($env:ORCA_CLI_COMMAND) { $env:ORCA_CLI_COMMAND } else { 'orca' }
$lead = (git rev-parse --show-toplevel) -replace '/', '\'
$leadName = Split-Path $lead -Leaf
$base = git branch --show-current          # new-child 는 기본 브랜치에서 갈라지므로 팀장 브랜치를 명시
$out = New-Item -ItemType Directory -Force -Path (Join-Path $env:TEMP "team-start-$(Get-Date -Format yyyyMMddHHmmss)")
$plan = [ordered]@{
  'gemini-1' = 'worker-1-env.md'
  'gemini-2' = 'worker-2-isolation.md'
  'gemini-3' = 'worker-3-ask-reply.md'
  'gemini-4' = 'worker-4-readme-check.md'
}
$starts = foreach ($n in $plan.Keys) {
  $spec = Join-Path $out "$n.md"
  $text = (Get-Content (Join-Path $lead "templates\kickoff\$($plan[$n])") -Raw -Encoding UTF8).
    Replace('{{NAME}}', $n).Replace('{{LEAD_WORKSPACE}}', $leadName).Replace('{{LEAD_PATH}}', $lead)
  [IO.File]::WriteAllText($spec, $text, (New-Object Text.UTF8Encoding $false))
  $p = Start-Process -FilePath $orca -NoNewWindow -PassThru -WorkingDirectory $lead `
    -ArgumentList "orchestration worker-start --environment local --spec-file `"$spec`" --worktree new-child --name $n --base-branch $base --agent antigravity --setup skip" `
    -RedirectStandardOutput "$out\$n.out" -RedirectStandardError "$out\$n.err"
  $null = $p.Handle
  [pscustomobject]@{ Name = $n; Process = $p }
}
foreach ($s in $starts) { $s.Process.WaitForExit(); "$($s.Name) exit $($s.Process.ExitCode)" }
Get-ChildItem $out -Filter *.out | ForEach-Object { "== $($_.Name)"; Get-Content $_.FullName }
```

- setup 훅이 정상인 저장소라면 `--setup skip`을 빼도 됩니다.
- receipt의 `dispatchId`를 적어 둡니다. 이후 작업은 같은 워커에게 `orca orchestration send --to dispatch:<id> --subject ... --body-file <파일>`로 이어서 맡깁니다.
- 실패한 start는 다시 실행하지 말고 `orca orchestration worker-list --environment local`로 먼저 상태를 확인합니다.

### 킥오프 통과 기준

| 워커 | 점검 | 통과 기준 |
| :--- | :--- | :--- |
| gemini-1 | 워커 환경 | git·orca·claude·node 정상, setup 훅 판정이 나옴 |
| gemini-2 | 워크트리 격리 | probe 파일이 워커 쪽에만 보이고 팀장 워크트리엔 안 보임 (PASS) |
| gemini-3 | ask/reply | 팀장이 `orca orchestration reply --id <msg> --body "<암호>"`로 답하고, 워커가 같은 암호를 보고 |
| gemini-4 | README 대조 | 불일치 목록 → 팀장이 검수 후 README 수정을 후속 작업으로 맡김 |

- **2026-12-10 omen_yuann PC (Orca `1.4.301`)**: 위 스크립트를 `--setup skip` 없이 실행해 4명 모두 시작, 4종 모두 통과했습니다.
- **2026-12-17 hp-yuann PC (Orca `1.4.302` → 진행 중 `1.4.312`로 자동 업데이트)**: 같은 스크립트를 `--setup skip` 없이 실행해 4종 모두 통과했습니다 (gemini-1은 node 미설치로 조건부). gemini-4는 README와 1.4.312의 차이(기준 버전, `orca account list` 필드, `account select` 인자)를 찾아 후속 수정을 맡겼습니다. 그런데 후속 작업을 받자마자 Antigravity 한도(`Individual quota reached`, 초기화까지 약 93시간)에 걸렸고, 등록된 계정이 하나뿐이라 옮길 곳이 없었습니다. 사용자 결정으로 워커를 `worker-stop` → `task-update --status failed --result cancelled` → `worker-release`로 정리하고 팀장이 README를 직접 고쳤습니다.
- **계정이 하나뿐이면 킥오프 4명만으로도 한도에 닿을 수 있습니다.** 킥오프 전에 주간 사용량(66%로 보였음)이 높으면 계정을 먼저 추가하거나, 후속 작업은 `--agent claude` 워커로 맡길 것을 고려합니다. 한도에 걸린 워커를 그대로 두면 Orca가 초기화 시각(`continuesAt`)에 알아서 이어 실행하므로, 다른 방법으로 끝낼 거라면 꼭 멈추고 Task를 failed로 바꿉니다.
- 킥오프 중 팀장 워크트리에 커밋 안 된 변경이 있으면 gemini-2 보고의 "부모 워크트리 `git status`"에 그대로 나옵니다. 워커가 만든 변경으로 오해하지 말고 `git diff`로 내용을 먼저 봅니다.
- gemini-3에게 줄 암호는 팀장이 그 자리에서 정해 답하면 됩니다. 워커가 같은 문자열을 보고하는지만 봅니다.
- gemini-4 후속 작업은 `send --to dispatch:<gemini-4 dispatch>`로 맡기고(README.md 하나만 수정·커밋, push 금지), 팀장이 diff를 읽은 뒤 `git merge --ff-only yuann2ai/gemini-4`로 병합합니다. 워커가 "다시 확인했다"고 쓴 문장이 실제로 확인한 것인지 꼭 봅니다. 예: 시험하지 않은 동작을 "1.4.301에서도 동일"이라고 적은 것을 팀장이 고쳤습니다.

## 5. 계정 자동 전환 켜기 (README 5절)

Antigravity 활성 계정은 PC 전체에 하나이고 모든 agy 워커가 공유합니다. 사용량 표시가 늦게 갱신되므로 70%에서 미리 전환합니다. Pro 계정은 90%에서 전환합니다(PC마다 `plans.json` 필요, 아래 참고).

```powershell
$script = '<팀장 워크트리>\tools\agy-account-rotate.ps1'
powershell -NoProfile -ExecutionPolicy Bypass -File $script -DryRun -Threshold 70 -LogPath "$env:TEMP\agy-dryrun.log"   # 먼저 시험
# 등록: README 5절의 Register-ScheduledTask 예시 (10분마다, -Threshold 70)
Get-Content "$env:LOCALAPPDATA\agy-rotate\rotate.log" -Tail 5          # 동작 확인
```

- **Antigravity 플랜(Plus/Pro)은 자동으로 구분되지 않습니다 (2026-12-23 omen_yuann PC, `agy 1.6.2`).** `orca account list --json`은 Claude·Codex에만 `planType`을 줍니다. 5시간 한도(`gemini-5h`)가 Pro 계정 2개에만 보였지만, 유료 안에서 Plus와 Pro를 가르는 근거는 찾지 못했습니다. 그래서 `%LOCALAPPDATA%\agy-rotate\plans.json`에 Pro 계정을 직접 적습니다. 저장소 밖 파일이라 PC마다 만들어야 하고, 없으면 그 PC는 모든 계정을 70%로 봅니다. 스케줄러는 다시 등록하지 않아도 되지만, 스케줄러가 가리키는 워크트리의 스크립트가 새 버전이어야 합니다. 전환할 때는 기준 미만인 Pro 계정을 먼저 고릅니다(무료 계정에는 워커 기본 모델이 없기 때문). 무료 계정이 활성인 동안 Pro 한도가 회복돼도, 활성 계정이 기준에 닿기 전에는 되돌아가지 않습니다.
- **Antigravity의 Claude/GPT 한도는 Gemini와 별개이고, Pro에서도 작습니다 (2026-12-23 omen_yuann PC).** `worker-start --agent antigravity --model claude-sonnet-5-5-high`로 띄운 워커 1명이 약 20분 만에 5시간 한도에 걸렸습니다(직전 표시값: 5시간 80%, 주간 40%). 원고 2쪽은 다 썼지만 빌드 확인 전에 멈췄으므로, 긴 배치가 아니라 짧은 검토·교정에 씁니다.
  - 무료 계정에는 Claude 모델이 없습니다. 작업 중에 활성 계정이 그런 계정으로 바뀌면 `Antigravity couldn't use claude-sonnet-5-5`(`modelUnavailable`)로 멈춥니다. 같은 워크트리를 `--worktree path:<경로>`로 지정하고 `--model` 없이 새 워커를 띄워 이어받게 했습니다.
  - **무료 계정에는 워커 기본 모델(`gemini-4-neon-high`)도 없습니다 (2026-12-23 omen_yuann PC).** Pro 계정의 5시간 한도가 차서 사용자가 무료 계정으로 바꾸자, 돌던 워커가 모두 `modelUnavailable`로 멈췄습니다. 이때 `orchestration send`로 재개하면 모델이 그대로라 다시 멈춥니다. 워커를 `worker-stop`한 뒤 같은 워크트리에 `--model gemini-helium-high`로 새 워커를 띄워 이어받게 합니다(쓰던 파일은 워크트리에 남음). Neon으로 계속하려면 Pro 계정의 초기화 시각을 기다립니다. 계정마다 쓸 수 있는 모델은 `agy models`로 확인합니다.
  - 워커 10명 안팎이 한 계정을 같이 쓰면 Pro의 5시간 한도도 약 35분 만에 찹니다. 여러 팀장 세션이 함께 돌릴 때는 워커 시작 시각을 나눕니다.
- **스케줄러가 가리키는 워크트리가 없어지면 자동 전환은 조용히 멈춥니다 (2026-12-23 omen_yuann PC).** `on_boarding`이 17:09쯤 지워진 뒤 `LastTaskResult`가 `4294770688`이 되고 `rotate.log`에 새 줄이 생기지 않았습니다. 워크트리를 정리하기 전에 `(Get-ScheduledTask -TaskName 'Orca agy account rotate').Actions.Arguments`의 경로를 확인합니다. 2026-12-24에 지워질 일이 없는 기본 체크아웃 `C:\Users\omen_yuann\orca\projects\ai-team\tools\agy-account-rotate.ps1`로 다시 등록했습니다.
- **Orca는 비활성 계정의 사용량을 새로 읽지 않습니다 (2026-12-24 omen_yuann PC).** Pro 계정 두 개의 5시간 한도가 이미 초기화됐는데도 16시간 전 값(100%)이 남아 있어 전환 후보에서 빠졌습니다. 그래서 스크립트는 `resetsAt`이 지난 한도를 0%로 봅니다. 다른 PC에서 같은 계정을 쓰고 있으면 실제 사용량은 더 높을 수 있고, 전환한 뒤 새로 읽은 값으로 다시 판단합니다.
- 시험할 때는 `-LogPath`를 임시 폴더로 주면 실제 로그(`%LOCALAPPDATA%\agy-rotate\rotate.log`)에 시험 기록이 섞이지 않습니다.
- 정상이면 `decision=ok | detail=below threshold`처럼 한 줄이 나오고 종료 코드는 `0`입니다 (2026-12-10 확인: Antigravity 계정 4개 인식, 활성 계정 10%).
- DryRun 사용량은 `weekly`와 `buckets` 중 큰 값이라 `orca account list`의 주간 사용량보다 높게 나올 수 있습니다 (2026-12-10 omen_yuann PC: 주간 10%, DryRun 33%).
- **Orca에 Antigravity 계정을 등록하지 않았으면 등록하지 않습니다.** `agy`로 로그인만 한 상태에서는 `result.antigravity.accounts`가 `[]`, `activeAccountId`가 `null`이고, 사용량은 `result.rateLimits.antigravity.weekly.usedPercent`에만 나옵니다(`rateLimits.antigravityAccounts`는 `[]`). 옮겨 갈 계정이 없으므로 먼저 Orca Settings > AI Provider Accounts에서 계정을 저장·추가합니다. 2026-12-17 hp-yuann PC는 이 상태였고 킥오프 시점 주간 사용량이 이미 66%였습니다.
- **계정 등급을 올린 직후에도 대기 계정의 사용량은 예전 값 그대로입니다.** 2026-12-19 hp-yuann PC: `yuann2ai`를 Pro로 올렸는데도 `orca account list --json`에는 이틀 전 값(`100%`)이 남아 DryRun이 `decision=no-candidate`(종료 코드 `2`)였습니다. `rateLimits.updatedAt`이 등급 변경 이전이면, 그 계정을 `orca account select --agent antigravity --account <id>`로 직접 활성화합니다. 약 10초 뒤 사용량이 새로 잡혔고(`3%`), 그다음 DryRun이 `decision=ok`가 되어 스케줄러를 등록했습니다. CLI에는 사용량만 새로 고치는 명령이 없습니다.
- **다른 계정이 모두 한도 근처면 등록을 미룹니다.** 옮겨 갈 후보가 없어 스크립트는 경고(종료 코드 `2`)만 남깁니다. 2026-12-10 omen_yuann PC는 4개 중 3개가 99~100%라 DryRun만 하고 등록은 미뤘습니다.
- **새 계정을 추가하면 Orca가 그 계정을 바로 활성 계정으로 바꿉니다.** 사용량이 아직 수집되지 않은 동안에는 DryRun이 `usage=null | decision=error | detail=active account usage unavailable`(종료 코드 `1`)로 끝나고 전환하지 않습니다 (2026-12-10 omen_yuann PC). 사용량이 `orca account list --json`에 잡힌 뒤 DryRun이 `decision=ok`가 되는지 다시 보고 스케줄러를 등록합니다.
  - 기다려도 안 잡히면 Orca 하단 사용량 패널에서 새로고침합니다. 바로 수집됐습니다(사용량 소모 없음). 패널의 숫자는 **남은 양**(`Weekly Limit Remaining`)이라, 패널 `97%`는 CLI·스크립트의 `usedPercent=3`과 같은 값입니다.
  - 새 계정이 활성이 된 것은 잠깐이었습니다. 몇 분 뒤 스크립트가 계정을 바꾸지 않았는데도 원래 선택한 계정(`result.antigravity.selectedAccountId`, `restoresSelectionAtLaunch: true`)으로 돌아가 있었습니다. 정확한 계기는 확인하지 못했습니다. 지금 어느 계정이 활성인지는 `activeAccountId`로 다시 확인합니다.
  - 대기 계정 사용량은 마지막으로 그 계정을 쓴 시점 값입니다(`rateLimits.updatedAt`). 며칠 전 값이면 주간 한도가 이미 초기화됐을 수 있습니다.
- **2026-12-10 omen_yuann PC 등록 완료**: 스크립트 경로는 팀장 워크트리(`...\workspaces\ai-team\on_boarding\tools\agy-account-rotate.ps1`)입니다. 등록 직후 `Start-ScheduledTask -TaskName 'Orca agy account rotate'`로 한 번 실행해 `LastTaskResult=0`과 실제 로그의 `decision=ok` 한 줄을 확인했습니다. 팀장 워크트리를 지우거나 옮기면 스케줄러가 스크립트를 찾지 못하므로 다시 등록합니다.
- **Orca 앱이 꺼져 있으면 매 실행이 `decision=error | detail=account list failed`(종료 코드 `1`)로 남습니다.** 스크립트는 `orca account list`로 사용량을 읽는데, 그 명령이 실패하기 때문입니다. 계정은 바꾸지 않으므로 위험하지 않고, Orca를 다시 켜면 다음 실행부터 정상으로 돌아옵니다. 2026-12-10 omen_yuann PC에서는 14:01~17:31에 이 오류가 이어졌고, Orca가 17:40에 다시 시작된 뒤 정상으로 돌아왔습니다(그 사이 Orca가 꺼져 있었다고 추정). Orca를 다시 켠 직후 한 번은 `active account not found`가 날 수 있습니다.
- **10분 간격 확인 사이에 사용량이 임계값을 건너뛰어 한도에 닿을 수 있습니다.** 2026-12-17 omen_yuann PC에서 워커 2명이 동시에 돌자 01:51 `usage=66%`(임계 70 미만)였다가 다음 확인 전에 주간 한도에 걸려 두 워커가 `Individual quota reached`로 멈췄습니다. 02:01 실행이 `usage=100% | decision=switch`로 n3n_sw 계정으로 바꿨고, Orca가 멈춘 두 워커를 같은 워크스페이스에서 이어서 실행해 둘 다 끝까지 완료했습니다(`--retry-of` 불필요). 워커 여러 명을 동시에 돌릴 때는 `-Threshold`를 더 낮추거나(예: 50), 멈춤 알림을 받으면 스크립트를 바로 한 번 실행하면 기다리는 시간이 줄어듭니다.
  - **멈춤 직후 바로 실행해도 전환되지 않을 수 있습니다.** 같은 날 16:46에 한도 알림 직후 `Start-ScheduledTask`로 돌렸을 때는 Orca가 아직 예전 값(`usage=58%`)을 들고 있어 `decision=ok`였습니다. `orca account list --json`을 한 번 호출해 Antigravity `rateLimits.updatedAt`이 갱신되고 `usedPercent=100`이 된 것을 확인한 뒤 다시 실행하자 `decision=switch`가 됐습니다.
  - **두 번째 멈춤 때는 Orca가 워커를 자동으로 이어 주지 않았습니다.** `orchestration send`가 `Queued ... delivery waits until a person continues the chat`로 대기했습니다. 그래서 `worker-stop`으로 멈춘 워커를 닫고, 같은 워크트리를 `--worktree path:<워크트리 경로>`로 지정해 "남은 일만" 적은 새 지시서로 워커를 다시 시작했습니다. 이미 커밋한 페이지는 지시서에 적어 다시 하지 않게 하고, 커밋 안 된 파일은 이어서 완성하게 했습니다.
- **모든 계정이 임계값을 넘으면 전환할 곳이 없습니다.** 2026-12-17 18:01 omen_yuann PC에서 `decision=no-candidate | detail=모든 계정이 임계값 이상`이 나왔고(활성 studyuann 87%), 그 직후 시작한 워커 2명은 커밋 하나 없이 바로 `Individual quota reached`(초기화까지 약 116시간)로 멈췄습니다. 새 배치를 시작하기 전에 로그 마지막 줄이 `no-candidate`인지 확인하고, 그렇다면 시작하지 말고 사용자에게 기다릴지·다른 에이전트로 돌릴지 먼저 묻습니다.
- **Claude 워커로 바꿔 돌려도 5시간 사용 한도에 걸릴 수 있습니다.** 2026-12-17 저녁 Claude 워커 2명이 `You've hit your 5-hour limit · resets 11:10pm`으로 멈췄고, Orca가 `continuesAt` 시각에 같은 워커를 알아서 이어 가 다음 날 아침에 둘 다 끝났습니다. 이 알림만으로는 `worker-stop`이나 재시작을 할 필요가 없습니다. 해제 시각이 지났는데도 멈춰 있을 때만 다른 에이전트로 다시 돌립니다.
- 작업 스케줄러 등록 여부는 `Get-ScheduledTask -TaskName 'Orca agy account rotate'`로 확인합니다. 아무것도 안 나오면 아직 등록되지 않은 것입니다.

## 6. GitHub 첫 푸시

```powershell
git remote add origin https://<소유계정>@github.com/<소유계정>/<저장소>.git
git push -u origin <팀장 브랜치>:main
```

- **첫 푸시는 사용자가 직접 터미널에서** 합니다. 에이전트 세션은 로그인 창을 띄울 수 없어 `Cannot prompt because user interactivity has been disabled`로 실패합니다.
- 원격 URL에 `<소유계정>@`을 넣어야 Git Credential Manager가 다른 저장 계정(예: 회사 계정)으로 푸시하지 않습니다. `gh` 로그인 계정과 git 저장 계정이 다를 수 있습니다.
- 첫 푸시 뒤에는 로그인 정보가 저장되어 팀장이 직접 올릴 수 있습니다. 로컬 브랜치 이름이 `main`과 다르면 `git push`만으로는 거부되므로 `git push origin HEAD:main`을 씁니다.
- push 뒤 추적이 안 걸려 있으면 `git branch -u origin/main`으로 연결합니다. `git status -sb`가 `## <브랜치>...origin/main`으로 나오면 됩니다.
- push 확인: `git ls-remote origin`의 `refs/heads/main` 해시가 `git rev-parse HEAD`와 같으면 됩니다.

### 6-A. 기존 GitHub 기록을 버리고 새로 시작할 때

이전 기록을 다른 저장소로 옮겨 둔 뒤(예: `yuann-n3n/ai-team`), 지금 파일만 담은 **부모 없는 커밋 하나**로 `main`을 덮어씁니다 (2026-12-10에 이렇게 함).

```powershell
git add <올릴 파일들>; git commit -m "chore: fresh start of ai-team"
$new = git commit-tree "HEAD^{tree}" -m "chore: fresh start of ai-team"   # 같은 파일, 부모 없는 커밋
git reset --soft $new                                                     # 작업 폴더는 그대로
git push -f origin HEAD:main                                              # 사용자가 직접 실행
```

- 다른 브랜치에서 갈라진 브랜치를 그냥 `-f`로 올리면 그 브랜치의 이전 커밋까지 같이 올라갑니다. 기록을 하나로 시작하려면 위처럼 부모 없는 커밋을 만듭니다.
- 받아 둔 zip 같은 참고 파일은 커밋하지 말고 `.gitignore`에 넣습니다.
- `-f`는 GitHub 쪽 기록을 지웁니다. 옮겨 둔 저장소에 기록이 있는지 먼저 확인합니다.

## 7. 여러 PC로 지휘 구조 만들기 (2026-12-19 구성)

지휘하는 PC는 main과 준main(hp) 두 대입니다(main급). hp는 서브가 아니라 main 대신 지휘하는 자리입니다. main과 hp가 각각 모든 서브에 직접 연결하고, 서브(work·cctv, 이후 mac)는 일만 받습니다. PC끼리는 Tailscale 주소의 `6768` 포트로 붙습니다.

```mermaid
flowchart TB
    main["<b>main · omen</b><br/>HP OMEN 16 노트북<br/>Ryzen AI 9 365 · RTX 5060 8GB · 31GB<br/>100.78.160.109"]
    hp["<b>준main · hp</b><br/>HP Victus 16 노트북<br/>Ryzen 7 7840HS · RTX 4060 8GB · 31GB<br/>100.66.40.83"]
    work["<b>서브 · work</b><br/>ASUS 데스크톱<br/>Ryzen 9 5900X · RX 580 · 32GB<br/>100.104.182.50"]
    cctv["<b>서브 · cctv</b><br/>ASUS 데스크톱<br/>Ryzen 9 5900X · RTX 4070 SUPER 12GB · 32GB<br/>100.65.166.70"]
    mac["<b>서브 · mac</b><br/>(추후 등록)"]

    subgraph lead["main급 (지휘)"]
        direction LR
        main <== 서로 연결 ==> hp
    end

    main --> work
    main --> cctv
    main -.-> mac
    hp -. 대리 지휘 .-> work
    hp -. 대리 지휘 .-> cctv
    hp -.-> mac
```

굵은 선은 main급 두 대가 서로 연결한 것, 실선은 main에서, 점선은 hp에서 서브로 연결한 것입니다(mac은 예정). 2026-12-19에 양쪽 모두 `runtimeConnectionState: connected`를 확인했습니다.

### 7-1. 자원표 (2026-12-19 조회)

| | main · omen | 준main · hp | 서브 · work | 서브 · cctv |
|---|---|---|---|---|
| 기기 | HP OMEN 16 노트북 | HP Victus 16 노트북 | ASUS 데스크톱 | ASUS 데스크톱 |
| CPU | Ryzen AI 9 365 (10C/20T) | Ryzen 7 7840HS (8C/16T) | Ryzen 9 5900X (12C/24T) | Ryzen 9 5900X (12C/24T) |
| RAM | 31GB | 31GB | 32GB | 32GB |
| GPU | RTX 5060 Laptop 8GB | RTX 4060 Laptop 8GB | RX 580 (CUDA 없음) | RTX 4070 SUPER 12GB |
| 디스크 남은 용량 | C 89 · D 1073 · G 85 GB | C 268 · D 1144 · G 255 GB | C 144 · D 372 · E 783 · G 137 GB | C 405 · D 1863 · E 1160 · G 1599 GB |
| 에이전트 CLI | claude · codex · agy | claude · codex(2026-12-30 설치·로그인) · agy | claude · codex · gemini · agy | claude · agy |
| 개발 도구 | node · git · gh · WSL(Ubuntu-24.04) | git · gh · WSL(Ubuntu-24.04) | node · git · gh · WSL(Ubuntu) | gh 만 (**git·node 없음**), WSL 배포판 없음 |
| Antigravity 계정 | 6개 (활성 yuann2ai) | 4개 (활성 yuann2ai) | 6개 (활성 yuann@n3n) | 4개 (활성 yuann2ai) |
| 기본 셸 | PowerShell | **cmd** | PowerShell(MSYS UCRT64) | PowerShell |

### 7-2. 역할

- **main · omen**: 전체 지휘, 문서·병합. 계정 자동 전환 스케줄러가 돈다.
- **준main · hp**: main급. main이 없을 때 서브(work·cctv)를 지휘하고, 서브로 일을 맡기지 않는다. 노트북이라 절전·종료되면 대리 지휘가 끊기므로 전원 설정(절전 끄기)을 확인한다.
- **work**: 일반 코딩 워커. 에이전트 CLI가 가장 많이 깔려 있어 codex·gemini 워커도 돌릴 수 있다. CUDA가 없으므로 GPU 작업은 맡기지 않는다.
- **cctv**: GPU·대용량 작업(로컬 모델, 영상, 데이터). 디스크가 가장 크다. 코딩 워커로 쓰려면 먼저 git·node를 설치해야 한다.

### 7-3. 겪은 함정

- **`winget install OpenAI.Codex` 뒤에 `codex` 명령이 안 잡힐 수 있습니다**(2026-12-30, hp, 0.180.0). 설치는 성공으로 나오지만 패키지 폴더에는 `codex-x86_64-pc-windows-msvc.exe`만 있었습니다. `%USERPROFILE%\.local\bin\codex.cmd` 래퍼를 만들어 그 exe를 부르게 하면 해결되고, `orca agent installed`에도 `codex`가 나타납니다. 로그인은 `codex login`(다른 PC의 브라우저로 승인하려면 `codex login --device-auth`)으로 따로 해야 합니다.
- **Antigravity 계정은 일부러 모든 PC에 같은 구글 계정을 연동해 두었습니다.** yuann2ai·studyuann·bch4980·bch4981은 네 PC에 모두, n3n_sw·yuann@n3n은 main·work에 있습니다. 한도는 계정 단위라 PC를 늘려도 늘지 않고, 같은 계정을 여러 PC에서 동시에 활성으로 쓰면 한도에 더 빨리 닿습니다(2026-12-19 조회 때 main·hp·cctv가 모두 yuann2ai 활성).
  - **운영 방침(2026-12-19 결정):** 서브는 계정을 하나씩 고정하고(2026-12-19: work=`studyuann`, cctv=`yuann2ai`(Pro, 5절 참고). 두 PC에는 스케줄러가 없어 `orca account select`로 한 번 바꾸면 그대로 유지됨), main급(main·hp)은 남은 계정 중에서 자유롭게 바꿔 씁니다. 그러면 서브 워커와 main급 워커가 같은 계정 한도를 나눠 쓰지 않습니다.
- **계정 자동 전환 스케줄러는 main과 hp에만 있습니다**(hp는 2026-12-19 등록). work·cctv에는 없으므로 그 PC의 계정은 자동으로 바뀌지 않습니다. 서브는 Pro 계정에 고정하는 방침이라 지금은 문제가 없습니다. `orca account list`는 `--environment`로 다른 PC를 조회할 수 없습니다.
- **페어링 목록은 PC마다 따로 저장됩니다.** `orca environment list --environment hp`는 거부되므로, hp의 연결은 hp에서 터미널을 열어 `orca environment list`로 확인합니다. 페어링 코드는 지휘하는 PC 하나에만 쓸 수 있으므로 새 sub는 main용·hp용 코드를 따로 만들어 각각 등록합니다(`tools/orca-pair-sub.ps1`).
- **원격 조회는 `orca terminal create --environment <이름> --worktree path:<홈 폴더> --command ...`로 합니다.** 기본 셸이 PC마다 달라서(hp는 cmd) PowerShell 문법은 `powershell -NoProfile -EncodedCommand <base64>`로 감싸면 안전합니다. 다 쓴 터미널은 `orca terminal close`로 닫습니다.
- **Orca의 "CLI 업데이트"에서 실패가 떠도 다시 시도부터 누르지 않습니다**(2026-12-24, main·hp). 먼저 그 PC에서 `<CLI> --version`을 확인합니다.
  - **Kilo CLI(npm 설치):** Orca가 실행하는 `kilo upgrade`가 "Install anyways?"라고 묻고, Orca는 답할 수 없어 매번 실패합니다. `npm install -g @kilocode/cli@latest`로 직접 올립니다.
  - **OpenCode(winget 설치):** Orca는 npm(`@opencode/cli`)의 최신 버전과 비교하는데 winget 등록이 늦으면(당시 npm 2.6.7, winget 2.6.5) 올릴 것이 없어 실패로 나옵니다. winget에 새 버전이 올라올 때까지 기다립니다.
  - **hp의 Claude Code:** 실패로 표시됐지만 실제로는 최신(2.1.358)이었습니다. 표시가 틀린 원인은 확인하지 못했습니다.

---

## 운영 원칙 (실제로 겪고 정한 것)

1. **지시서는 그 자체로 끝낼 수 있게** — 대상, 할 일, 수정 가능한 범위, 금지 사항, 보고 형식을 모두 적습니다. 여러 줄 지시는 `--spec-file` / `--body-file`.
2. **단계마다 커밋** — 워커가 한도에 걸려 `--retry-of`로 다시 시작하면 대화 맥락은 사라지고 지시서와 커밋만 남습니다.
3. **파일 하나는 워커 하나** — 같은 파일을 여러 워커에게 나누면 충돌합니다.
4. **`--base-branch <팀장 브랜치>`** — `new-child`는 기본 브랜치(master)에서 갈라집니다.
5. **new-child 워커는 끝나도 열려 있음** — 더 안 쓸 워커는 `orca orchestration worker-release --dispatch <id>`.
6. **계정 공유 주의** — 다른 워크스페이스의 팀장도 agy 워커를 띄우면 같은 계정을 나눠 씁니다. 한도에 걸리면: `orca account select` → `worker-stop` → (Task가 failed가 아니면) `task-update --id <task> --status failed` → `worker-start --task <id> --retry-of <dispatch>`. `--retry-of`는 failed Task만 받습니다.
7. **팀장이 검수** — 워커 보고를 받으면 diff를 직접 확인한 뒤 팀장 브랜치에 병합·푸시합니다.
8. **README가 기준** — 운영 방식이 바뀌면 이 저장소의 README와 이 문서를 고칩니다.

## 체크리스트

- [ ] 사전 점검 통과 (1절)
- [ ] 초기 커밋(또는 `git clone`), Orca 등록, setup 훅 확인 (2절·2-A절)
- [ ] 워커 4명 시작, 킥오프 4종 통과 (4절)
- [ ] 계정 자동 전환 등록, 로그 확인 (5절)
- [ ] GitHub 첫 푸시, `git status -sb`가 `origin/main` 추적 (6절)
