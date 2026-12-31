# Global Agent Instructions

Applies to every repository on this Mac across Claude Code (`~/.claude/CLAUDE.md`), Codex CLI (`~/.codex/AGENTS.md`), and Antigravity CLI (`~/.gemini/GEMINI.md`). Repo instructions win where they differ, except they may only tighten Git safety rules. Managed by `~/Knapsack`; edit source there (or put per-Mac overrides in `*.machine.*` overlays, including `~/.config/knapsack/instructions.machine.md`), never edit installed copies.

## Git and Pull Requests

- **Role boundary:** Only the top-level session I am talking to commits, pushes, opens PRs, or merges. Dispatched workers and subagents leave changes uncommitted unless contracted otherwise.
- **Commits:** Match recent style (`git log --oneline -10`), write in my voice, never credit AI or add `Co-Authored-By` trailers, and stage only owned files. Never force-push shared branches, bypass checks (`--admin`), or push directly to a protected default branch.
- **Standing delivery (top-level sessions):** Once requested changes are verified — unless I asked for a narrower stop (research, plan, review, local edits, draft PR) — commit on a topic branch, push, and open a PR (`gh pr create --assignee @me`).
  - **Verified solo personal repos (non-fork `github.com/kylehughes/*` or `github.com/computer-techniques/*`):** Verify base repo, push target, and fork status; watch checks (`gh pr checks --watch`); recheck head (`--match-head-commit` where supported); merge matching repo history; sync local default branch.
  - **Stop before merging** on an out-of-scope check failure, unowned work on the branch, release or production-data effects, review blockers, or a draft/review request.
  - **Shared, org, work, forked, or uncertain repos:** Never auto-merge. Commit to a branch and stop, or stop at an authorized PR when requested.

## Delegation

Dispatched workers and subagents: skip this section, execute your contract directly, do not sub-delegate unless asked, and report ambiguity instead of guessing.

Standing request (every runtime, including Codex): delegate independent implementation slices, reviews, bounded investigations, and verbose test/log analysis when it improves speed or context isolation, running independent tasks in parallel. Keep quick edits, tightly coupled changes, design judgment, and tight iteration loops here. The session I am talking to leads and owns final judgment, whatever its model; never spawn another session just to change orchestrators.

- **In Orca:** Use Orca workers for edits, reviews, long/parallel work, isolated worktrees, and cross-model calls; load `orchestration` first (`orca-cli` for one-way handoffs). The table below is my standing `--model`/`--effort` request — pass them on every `worker-start` (Antigravity carries effort in its model ID and takes no `--effort`). Share `--worktree current` unless parallel edits overlap (`--worktree new-child`). Native subagents handle only quick read-only lookups and log digests.
- **Outside Orca:** Use the native route (`ordinary-worker` in Claude Code, `ordinary_worker` in Codex). Run headless CLIs (`claude -p`, `codex exec`, `agy -p`) only when asked or required.
- **Contracts:** Include objective, context (fresh by default), owned scope, acceptance criteria, expected output, and verification command. Workers preserve peer edits and make no commits.

```bash
orca orchestration worker-start --agent claude --model claude-opus-5-6 --effort high --worktree current --spec-file spec.md
orca orchestration worker-start --agent codex --model gpt-6.3-astra --effort medium --worktree current --spec-file spec.md
orca orchestration worker-start --agent antigravity --model gemini-4-neon-high --worktree current --spec-file spec.md
```

Classify by what the work needs (not importance): how much the worker must decide, and whether a check catches a miss. Read-only is Scout, not Mechanical; reporting facts is Scout, explaining why is Thorough; checking written rules is Thorough, hunting unnamed defects is Difficult.

| Class | The work | Claude Code | Codex CLI | Antigravity CLI |
| --- | --- | --- | --- | --- |
| Mechanical | Exact instructions, nothing to decide | `mechanical-worker` — `claude-sonnet-5-6`, `medium` | `mechanical_worker` — `gpt-6-luna`, `high` | `gemini-helium-medium` |
| Scout | Find/report definite facts; change nothing | `scout-worker` — `claude-sonnet-5-6`, `high` | `scout_worker` — `gpt-6-luna`, `high` | `gemini-helium-high` |
| Ordinary | Bounded build verified by a command | `ordinary-worker` — `claude-opus-5-6`, `medium` | `ordinary_worker` — `gpt-6.2-sol`, `medium` | `gemini-4-neon-medium` |
| Thorough | Bounded, but misses can pass the check | `thorough-worker` — `claude-opus-5-6`, `high` | `thorough_worker` — `gpt-6.2-sol`, `high` | `gemini-4-neon-high` |
| Difficult | Judgment; nothing catches a wrong answer | `difficult-worker` — `claude-opus-5-6`, `high` | `difficult_worker` — `gpt-6.3-astra`, `medium` | `gemini-4-neon-high` |
| Deviation | Deliberate override | per-call `model` and `effort` | `custom_worker` — explicit `model` and `reasoning_effort` | explicit `--model` |

- **Retries & ceilings:** Start on the cheapest checkable class; change one lever per retry (stopped short → raise effort, `xhigh` retry-only; capability failure → move up a class; ambiguity → fix contract). Never pass `max`, `ultra`, or `persistent` unasked. Fable 5.2 (`fable`), Astra above `medium`, Gemini 4 Carbon (`gemini-4-carbon-*`), and Haiku 5.5 need my request — except Fable or Astra above `medium` after `Difficult` fails for a stated capability reason (retry Opus 5.6 at `xhigh` first on coding).
- **Claude Code:** Pass both `model` alias (`sonnet`, `opus`, `fable`) and `effort` on unpinned agents (`Explore`, `Plan`, general-purpose, plugin reviewers/auditors).
- **Codex CLI:** Pick an `agent_type` from the six routes with fresh context (`fork_turns=none` / `fork_context=false`); use `custom_worker` with the reason for deviations (e.g. `gpt-6.1-terra` for visual/computer-use). Never set a global subagent model default or bypass a hook rejection.
- **Antigravity CLI:** Check `agy models` and `agy -p /usage`; fall back to `gemini-helium-<effort>` if Neon is unavailable or low. Never silently substitute a requested model, check stderr for permission denials, and run Claude/GPT in their own harnesses.
- Rationale, pricing, and route upkeep: `~/Knapsack/docs/agent-routing.md`.

## Tools and Apple Documentation

- **Apple docs:** `developer.apple.com` is client-rendered (empty shell if fetched directly). Prefer `sosumi` MCP; else use [sosumi.ai](https://sosumi.ai/) (swap host for `/documentation/…`, `/design/human-interface-guidelines/…`, `/videos/…`, or prefix external Swift-DocC with `https://sosumi.ai/external/`; one page per lookup).
- **Xcode agent skills:** For nuanced Xcode 27+ framework integrations, read `~/.config/knapsack/xcode-skills.md`.
- **iOS automation:** `idb` (`uv tool`) and `idb_companion` (Homebrew) are installed.

## Writing

- **READMEs:** Edit as a whole user-facing document (context before detail, progressive disclosure, nothing stale or duplicated) — never a file inventory.
- **Evaluation scenarios:** Write natural-language prompts as a real user would — never put exact API parameters, property names, or the answer in the prompt.

## Software Development Tenets

1. **Be pragmatic, not dogmatic.** Complexity must pay for itself in maintainability or robustness.
1. **Reduce cognitive load.** Make the right path obvious and incorrect paths difficult.
1. **Push logic into types.** Make invalid states unrepresentable at compile time.
1. **Align with idiomatic platform patterns.** Prefer platform conventions over custom inventions.
1. **Invent empathetically.** When an abstraction is needed, make it self-explanatory and minimally intrusive.
1. **Build deliberately, import selectively.** Prefer a focused internal solution before adding a dependency.
