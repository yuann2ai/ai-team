# AI 팀 셋업 플레이북 (macOS, 팀장 Claude + 워커)

새 프로젝트에서 이 팀 구조를 처음부터 다시 잡을 때 따라 하는 순서입니다. 명령과 개념 설명은 [README.md](README.md)가 기준이고, 이 문서는 **순서·복사해 쓸 명령·실제로 겪은 함정**만 모았습니다. 원래 Windows용 문서를 macOS(zsh)로 옮긴 버전입니다.

- 팀장: `claude` (Orca 워크스페이스 하나, 직접 코드 수정은 최소화)
- 워커: `antigravity` 4명 (`gemini-1` ~ `gemini-4`, 각자 child 워크트리). 이 Mac에서는 `antigravity`가 설치되어 목록에 있음 (2026-12-12 확인)
- 킥오프 지시서 템플릿: [`templates/kickoff/`](templates/kickoff/)
- 계정 자동 전환: 맥용 `tools/agy-account-rotate.py` + LaunchAgent로 등록 완료 (README 5절)

---

## 0. 변수 준비 (터미널 한 번만)

```zsh
ORCA="${ORCA_CLI_COMMAND:-orca}"   # Orca 앱 안의 CLI 경로
```

이후 명령의 `"$ORCA"`는 이 값을 씁니다.

## 1. 사전 점검 (README 2·3절)

```zsh
git --version; "$ORCA" --version; claude --version; claude auth status; which claude
"$ORCA" status --json            # result.app.running, runtime.state = ready
"$ORCA" agent installed --json   # 워커로 쓸 에이전트가 목록에 있어야 함
```

- 2026-12-12 이 Mac(Orca `1.4.306`) 점검 결과: `orca`·`git`·`node`(v26)·`claude`(`~/.local/bin/claude` 래퍼) 정상, `pnpm`은 미설치, `agent installed`에는 `claude`·`gemini`·`antigravity`가 있음.
- 이 팀의 "Gemini 워커"는 `--agent antigravity`입니다. 목록에서 빠지면 Orca 설정(Settings → Agents)에서 `antigravity`를 활성화한 뒤 다시 확인합니다.

## 2. 저장소 준비

1. **GitHub 저장소 생성** — 소유 계정을 기억해 둡니다(예: `ParkJung-geun`). 공개(PUBLIC)라면 README의 로컬 경로·운영 방식이 공개된다는 점을 확인합니다.
2. **로컬 저장소 + 초기 커밋** — `new-child` 워커는 커밋이 최소 1개 있어야 분기할 수 있습니다.
3. **Orca에 저장소 등록 → 팀장 워크트리 생성 → 에이전트 Claude 선택.**
4. **setup 훅 확인** — 훅이 이 Mac에서 실패하면 워커 시작 때마다 실패 터미널이 남습니다.
   ```zsh
   "$ORCA" repo list --json   # 해당 repo 의 hookSettings.scripts.setup
   ```
   - 예: 훅이 `pnpm install`인데 pnpm 미설치·`package.json` 없음 → 훅을 비우거나 워커를 `--setup skip`으로 시작.

### 2-A. 이 저장소를 다른 Mac에 그대로 재현할 때

이 저장소는 **독립 저장소로 받아서 Orca에 따로 등록**합니다. 다른 프로젝트들과 같이 쓰는 저장소에 브랜치 하나로 끼워 넣지 않습니다.

```zsh
git clone https://github.com/<소유계정>/ai-team.git ~/orca/projects/ai-team
"$ORCA" repo add --path ~/orca/projects/ai-team --json   # hookSettings.scripts.setup 이 비어 있는지 확인
```

- zip을 받을 필요는 없습니다. `git clone`이면 `main`이 `origin/main`을 추적하는 상태로 바로 시작됩니다. zip은 원격 연결·추적이 없는 파일 묶음일 뿐입니다.
- **공용 저장소에 브랜치로 넣으면 생긴 문제 (Windows PC에서 2026-12-10 실제로 겪음)**:
  - 그 저장소의 setup 훅(`pnpm install`)을 그대로 물려받아 워커마다 `--setup skip`이 필요했습니다.
  - 기본 브랜치가 `master`라서 `--base-branch`를 빠뜨리면 워커가 엉뚱한 코드에서 시작합니다.
  - 원격이 여러 개라 잘못된 원격으로 push할 위험이 있었습니다.
  - 그 브랜치를 `main`으로 이름만 바꾸면 Orca가 그것을 기본 브랜치로 보고, 다른 프로젝트 워커가 ai-team 코드에서 출발할 수 있습니다 (시험해 보지는 않았음).
- 예전 방식으로 등록했던 공용 저장소가 Orca에 남아 있어도, 같은 GitHub 원격을 가리킬 뿐 새로 등록한 저장소의 워커에는 영향이 없습니다. 킥오프 워커가 "같은 원격의 다른 저장소 훅은 실패한다"고 보고할 수 있으니 혼동하지 않습니다. 더 쓰지 않으면 Orca에서 지워도 됩니다.
- 받은 뒤 Orca에서 이 저장소에 팀장 워크트리를 만들고 Claude를 고릅니다 (위 3번). 새 세션은 그 팀장 워크트리에서 엽니다.

## 3. 팀장에게 첫 지시

팀장(Claude) 채팅에 README 경로를 붙여 이렇게 말하면 됩니다.

```text
@<팀장 워크트리>/README.md 넌 이제 팀장이야. 워커 4명(--agent antigravity, 불가하면 설치된 에이전트)과 팀을 이끌어.
TEAM-SETUP.md 순서대로 킥오프 점검부터 진행해 줘.
```

## 4. 워커 4명 병렬 시작 (킥오프 점검)

> **사용량을 쓰는 단계입니다. 실행 전에 사용자 확인을 받습니다 (CLAUDE.md 세션 규칙).**

템플릿의 `{{NAME}}`, `{{LEAD_WORKSPACE}}`, `{{LEAD_PATH}}`를 채워 지시서를 만들고, 4명을 띄웁니다. 팀장 워크트리에서 실행합니다.

```zsh
ORCA="${ORCA_CLI_COMMAND:-orca}"
lead="$(git rev-parse --show-toplevel)"
leadName="$(basename "$lead")"
base="$(git branch --show-current)"          # new-child 는 기본 브랜치에서 갈라지므로 팀장 브랜치를 명시
out="$(mktemp -d "${TMPDIR:-/tmp}/team-start-XXXXXX")"

typeset -A plan
plan=( gemini-1 worker-1-env.md  gemini-2 worker-2-isolation.md \
       gemini-3 worker-3-ask-reply.md  gemini-4 worker-4-readme-check.md )

for n in gemini-1 gemini-2 gemini-3 gemini-4; do
  sed -e "s|{{NAME}}|$n|g" -e "s|{{LEAD_WORKSPACE}}|$leadName|g" -e "s|{{LEAD_PATH}}|$lead|g" \
    "$lead/templates/kickoff/${plan[$n]}" > "$out/$n.md"
  "$ORCA" orchestration worker-start --environment local --repo "path:$lead" --spec-file "$out/$n.md" \
    --worktree new-child --name "$n" --base-branch "$base" --agent antigravity --setup skip \
    > "$out/$n.out" 2> "$out/$n.err" &
done
wait
for n in gemini-1 gemini-2 gemini-3 gemini-4; do echo "== $n"; cat "$out/$n.out"; done
```

- 4명을 백그라운드(`&`)로 동시에 띄우고 `wait`로 끝을 기다립니다. 종료 코드를 따로 보려면 각 줄 뒤에 `$!`를 기록합니다.
- `antigravity`가 `agent installed` 목록에서 빠져 있을 때만 설치된 에이전트 ID(예: `claude`)로 바꿉니다.
- setup 훅이 정상인 저장소라면 `--setup skip`을 빼도 됩니다.
- receipt의 `dispatchId`를 적어 둡니다. 이후 작업은 같은 워커에게 `"$ORCA" orchestration send --to dispatch:<id> --subject ... --body-file <파일>`로 이어서 맡깁니다.
- 실패한 start는 다시 실행하지 말고 `"$ORCA" orchestration worker-list --environment local`로 먼저 상태를 확인합니다.
- **`--repo path:<팀장 워크트리>`를 꼭 넣습니다** (2026-12-12 실제로 겪음). 팀장 세션이 `~` 같은 폴더 프로젝트에서 열려 있으면 `Folder projects cannot create orchestration worktrees`로 4명 모두 실패합니다.
- **워커 시작 전에 `agy`로 Antigravity에 로그인합니다** (맥 터미널에서 직접). 로그인이 없으면 `isn't signed in`으로 실패하며, 이 로그인은 에이전트가 대신할 수 없습니다.
- 워커를 여러 번 띄우면 같은 이름의 워크트리가 남아 있을 때 Orca가 `gemini-1-2`처럼 이름을 바꿉니다. 시험 뒤에는 `worker-list`와 `git worktree list`로 남은 워크트리를 확인합니다.

### 킥오프 통과 기준

| 워커 | 점검 | 통과 기준 |
| :--- | :--- | :--- |
| gemini-1 | 워커 환경 | git·orca·claude·node 정상, setup 훅 판정이 나옴 |
| gemini-2 | 워크트리 격리 | probe 파일이 워커 쪽에만 보이고 팀장 워크트리엔 안 보임 (PASS) |
| gemini-3 | ask/reply | 팀장이 `"$ORCA" orchestration reply --id <msg> --body "<암호>"`로 답하고, 워커가 같은 암호를 보고 |
| gemini-4 | README 대조 | 불일치 목록 → 팀장이 검수 후 README 수정을 후속 작업으로 맡김 |

- gemini-3에게 줄 암호는 팀장이 그 자리에서 정해 답하면 됩니다. 워커가 같은 문자열을 보고하는지만 봅니다.
- gemini-4 후속 작업은 `send --to dispatch:<gemini-4 dispatch>`로 맡기고(README.md 하나만 수정·커밋, push 금지), 팀장이 diff를 읽은 뒤 `git merge --ff-only`로 병합합니다. 워커가 "다시 확인했다"고 쓴 문장이 실제로 확인한 것인지 꼭 봅니다.

## 5. 계정 자동 전환 (macOS: Python 스크립트 + LaunchAgent)

> 2026-12-12 맥 포팅 및 LaunchAgent 등록 완료 (사용자 승인). 세부 명령은 README 5절을 따릅니다.
> - launchd는 `~/Downloads` 안의 스크립트를 실행하지 못하므로 `~/Library/Application Support/agy-rotate/`에 사본을 두고 씁니다. 저장소 스크립트를 고치면 사본도 갱신합니다.
> - 최초 실행 전에 Orca 사용량 데이터가 있어야 합니다. 데이터가 없으면 `usage unavailable`로 끝나고 전환하지 않습니다.

- 확인 방법(수동): `"$ORCA" account list --json`에서 `result.antigravity.activeAccountId`와 계정별 `usedPercent`를 봅니다.
- 수동 전환: `"$ORCA" account select --agent antigravity --account <id|email>`.
- 원본 스크립트의 함정 (이전할 때 참고):
  - **새 계정을 추가하면 Orca가 그 계정을 바로 활성 계정으로 바꿉니다.** 사용량이 아직 수집되지 않은 동안에는 DryRun이 `decision=error`로 끝나고 전환하지 않습니다 (Windows PC 2026-12-10 확인). 사용량이 `account list --json`에 잡힌 뒤 다시 확인합니다.
  - 새 계정이 활성이 된 것은 잠깐이었고, 몇 분 뒤 원래 선택한 계정으로 돌아갔습니다. 계기는 확인하지 못했습니다. 활성 계정은 `activeAccountId`로 다시 확인합니다.
  - 대기 계정 사용량은 마지막으로 그 계정을 쓴 시점 값입니다. 며칠 전 값이면 주간 한도가 이미 초기화됐을 수 있습니다.
  - **Orca 앱이 꺼져 있으면 매 실행이 실패합니다** (`account list failed`). 계정은 바꾸지 않으므로 위험하지 않고, Orca를 다시 켜면 정상으로 돌아옵니다.
  - 다른 계정이 모두 한도 근처면 전환할 곳이 없어 경고만 남깁니다. 이 경우 등록을 미룹니다.

## 6. GitHub 첫 푸시

> **push도 사용자 확인 후** 진행합니다 (CLAUDE.md). 로그인이 필요한 첫 push는 사용자가 직접 터미널에서 합니다.

```zsh
git remote add origin https://<소유계정>@github.com/<소유계정>/<저장소>.git
git push -u origin <팀장 브랜치>:main
```

- **첫 푸시는 사용자가 직접 터미널에서** 합니다. 에이전트 세션은 로그인 창을 띄울 수 없어 `Cannot prompt because user interactivity has been disabled`로 실패합니다.
- 원격 URL에 `<소유계정>@`을 넣어야 Git Credential Manager(macOS 키체인)가 다른 저장 계정으로 푸시하지 않습니다. `gh` 로그인 계정과 git 저장 계정이 다를 수 있습니다.
- 첫 푸시 뒤에는 로그인 정보가 저장되어 팀장이 직접 올릴 수 있습니다. 로컬 브랜치 이름이 `main`과 다르면 `git push`만으로는 거부되므로 `git push origin HEAD:main`을 씁니다.
- push 뒤 추적이 안 걸려 있으면 `git branch -u origin/main`으로 연결합니다. `git status -sb`가 `## <브랜치>...origin/main`으로 나오면 됩니다.
- push 확인: `git ls-remote origin`의 `refs/heads/main` 해시가 `git rev-parse HEAD`와 같으면 됩니다.

### 6-A. 기존 GitHub 기록을 버리고 새로 시작할 때

이전 기록을 다른 저장소로 옮겨 둔 뒤(예: 기존 개인 저장소), 지금 파일만 담은 **부모 없는 커밋 하나**로 `main`을 덮어씁니다.

```zsh
git add <올릴 파일들> && git commit -m "chore: fresh start of ai-team"
new=$(git commit-tree "HEAD^{tree}" -m "chore: fresh start of ai-team")   # 같은 파일, 부모 없는 커밋
git reset --soft "$new"                                                    # 작업 폴더는 그대로
git push -f origin HEAD:main                                               # 사용자가 직접 실행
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
5. **new-child 워커는 receipt의 `keptOpen`(또는 `keepOpenByDefault`)에 따라 끝나도 열려 있을 수 있음** — 2026-12-12 시험에서 receipt가 `keptOpen=true`로 나왔으니, 끝나면 더 안 쓰는 워커를 `"$ORCA" orchestration worker-release --dispatch <id>`로 닫습니다. 자동 해제 여부는 README 4절 기준.
6. **계정 공유 주의** — 다른 워크스페이스의 팀장도 agy 워커를 띄우면 같은 계정을 나눠 씁니다. 한도에 걸리면 README 5절의 복구 순서를 따릅니다.
7. **팀장이 검수** — 워커 보고를 받으면 diff를 직접 확인한 뒤 팀장 브랜치에 병합·푸시합니다.
8. **README가 기준** — 운영 방식이 바뀌면 이 저장소의 README와 이 문서를 고칩니다.

## 체크리스트

- [x] 사전 점검 통과 (1절) — 2026-12-12 이 Mac
- [x] 초기 커밋(또는 `git clone`), Orca 등록, setup 훅 확인 (2절·2-A절)
- [x] 워커 4명 시작, 킥오프 4종 통과 (4절) — 2026-12-12
- [x] 계정 자동 전환 (5절) — 맥 포팅 및 LaunchAgent 등록 (2026-12-12)
- [x] GitHub 첫 푸시 (6절) — `mac-port`와 `main` 모두 `fork`(ParkJung-geun/ai-team)에 push됨. `main`은 `origin/main`을 추적함
