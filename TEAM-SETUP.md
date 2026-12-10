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

## 2. 저장소 준비

1. **GitHub 저장소 생성** — 소유 계정을 기억해 둡니다(예: `yuann2ai`). 공개(PUBLIC)라면 README의 로컬 경로·운영 방식이 공개된다는 점을 확인합니다.
2. **로컬 저장소 + 초기 커밋** — `new-child` 워커는 커밋이 최소 1개 있어야 분기할 수 있습니다.
3. **Orca에 저장소 등록 → 팀장 워크트리 생성 → 에이전트 Claude 선택.**
4. **setup 훅 확인** — 훅이 이 PC에서 실패하면 워커 시작 때마다 실패 터미널이 남습니다.
   ```powershell
   orca repo list --json   # 해당 repo 의 hookSettings.scripts.setup
   ```
   - 예: 훅이 `pnpm install`인데 pnpm 미설치·`package.json` 없음 → 훅을 비우거나 워커를 `--setup skip`으로 시작.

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

## 5. 계정 자동 전환 켜기 (README 5절)

Antigravity 활성 계정은 PC 전체에 하나이고 모든 agy 워커가 공유합니다. 사용량 표시가 늦게 갱신되므로 70%에서 미리 전환합니다.

```powershell
$script = '<팀장 워크트리>\tools\agy-account-rotate.ps1'
powershell -NoProfile -ExecutionPolicy Bypass -File $script -DryRun   # 먼저 시험
# 등록: README 5절의 Register-ScheduledTask 예시 (10분마다, -Threshold 70)
Get-Content "$env:LOCALAPPDATA\agy-rotate\rotate.log" -Tail 5          # 동작 확인
```

## 6. GitHub 첫 푸시

```powershell
git remote add origin https://<소유계정>@github.com/<소유계정>/<저장소>.git
git push -u origin <팀장 브랜치>:main
```

- **첫 푸시는 사용자가 직접 터미널에서** 합니다. 에이전트 세션은 로그인 창을 띄울 수 없어 `Cannot prompt because user interactivity has been disabled`로 실패합니다.
- 원격 URL에 `<소유계정>@`을 넣어야 Git Credential Manager가 다른 저장 계정(예: 회사 계정)으로 푸시하지 않습니다. `gh` 로그인 계정과 git 저장 계정이 다를 수 있습니다.
- 첫 푸시 뒤에는 로그인 정보가 저장되어 팀장이 직접 올릴 수 있습니다. 로컬 브랜치 이름이 `main`과 다르면 `git push`만으로는 거부되므로 `git push origin HEAD:main`을 씁니다.

---

## 운영 원칙 (실제로 겪고 정한 것)

1. **지시서는 그 자체로 끝낼 수 있게** — 대상, 할 일, 수정 가능한 범위, 금지 사항, 보고 형식을 모두 적습니다. 여러 줄 지시는 `--spec-file` / `--body-file`.
2. **단계마다 커밋** — 워커가 한도에 걸려 `--retry-of`로 다시 시작하면 대화 맥락은 사라지고 지시서와 커밋만 남습니다.
3. **파일 하나는 워커 하나** — 같은 파일을 여러 워커에게 나누면 충돌합니다.
4. **`--base-branch <팀장 브랜치>`** — `new-child`는 기본 브랜치(master)에서 갈라집니다.
5. **new-child 워커는 끝나도 열려 있음** — 더 안 쓸 워커는 `orca orchestration worker-release --dispatch <id>`.
6. **계정 공유 주의** — 다른 워크스페이스의 팀장도 agy 워커를 띄우면 같은 계정을 나눠 씁니다. 한도에 걸리면: `orca account select` → `worker-stop` → `worker-start --task <id> --retry-of <dispatch>`.
7. **팀장이 검수** — 워커 보고를 받으면 diff를 직접 확인한 뒤 팀장 브랜치에 병합·푸시합니다.
8. **README가 기준** — 운영 방식이 바뀌면 이 저장소의 README와 이 문서를 고칩니다.

## 체크리스트

- [ ] 사전 점검 통과 (1절)
- [ ] 초기 커밋, Orca 등록, setup 훅 확인 (2절)
- [ ] 워커 4명 시작, 킥오프 4종 통과 (4절)
- [ ] 계정 자동 전환 등록, 로그 확인 (5절)
- [ ] GitHub 첫 푸시, `git status -sb`가 `origin/main` 추적 (6절)
