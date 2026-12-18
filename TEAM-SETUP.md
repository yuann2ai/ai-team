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

Antigravity 활성 계정은 PC 전체에 하나이고 모든 agy 워커가 공유합니다. 사용량 표시가 늦게 갱신되므로 70%에서 미리 전환합니다.

```powershell
$script = '<팀장 워크트리>\tools\agy-account-rotate.ps1'
powershell -NoProfile -ExecutionPolicy Bypass -File $script -DryRun -Threshold 70 -LogPath "$env:TEMP\agy-dryrun.log"   # 먼저 시험
# 등록: README 5절의 Register-ScheduledTask 예시 (10분마다, -Threshold 70)
Get-Content "$env:LOCALAPPDATA\agy-rotate\rotate.log" -Tail 5          # 동작 확인
```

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
