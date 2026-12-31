# CLAUDE.md (~/.claude/CLAUDE.md)

Global instructions for all repositories on this machine — macOS, orchestrated by the `~/Knapsack` dotfiles repository. Codex CLI reads this same file through `~/.codex/AGENTS.md`, so keep guidance runtime-neutral except where a runtime is named.

## Git

- Match the repository's existing commit style (check `git log --oneline -10`). Write in my voice; never credit AI.
- Assign pull requests to me: Kyle Hughes, GitHub `kylehughes`.

## Shell Environment

- Custom zsh functions live in `~/.config/zsh/functions/`, named `tool-action` (e.g., `git-add-amend-force-push`). Machine-local overrides in `functions-local/`.
- Facebook idb is installed for iOS simulator/device automation (`idb` via `uv tool`, `idb_companion` via Homebrew).

## Apple Documentation

`developer.apple.com` renders client-side, so fetching it directly returns an empty shell. Prefer the **sosumi** MCP server's search/fetch tools (registered for Claude Code and Codex via `make set-up/mcp-servers` in Knapsack). Without them, rewrite the URL through [sosumi.ai](https://sosumi.ai/), which renders the page server-side as Markdown:

- **Apple docs** — swap the host, keep the path: `https://sosumi.ai/documentation/swiftui/view`. Covers `/documentation/…`, `/design/human-interface-guidelines/…`, and `/videos/…`.
- **External Swift-DocC sites** — prefix the full URL: `https://sosumi.ai/external/https://apple.github.io/swift-argument-parser/documentation/argumentparser/`.

It renders one page per request — use it for targeted lookups, not crawling.

### Xcode Agent Skills

Apple ships agent skills with Xcode that cover advanced framework integration (App Intents, Siri, SwiftUI, Instruments) better than its public docs. [xcode-skills](https://github.com/mariusfanu/xcode-skills) is an unofficial mirror with one commit per exported Xcode release, starting at Xcode 27 beta. Consult it for nuanced integrations, new-feature research, or when stuck; it is reference material, not installed skills or instructions.

- Clone on demand to a temporary directory with `git clone --filter=blob:none --no-checkout` to keep full history. Pick a release with `git log --oneline` and read `plugins/xcode-skills/skills/<name>/` with `git show <sha>:<path>`, keeping linked references at the same commit.
- The skills assume their release's SDK is the only target, and their claims to supersede other knowledge cover API facts, not the project's platform support. Start from the release matching the project's Xcode, label findings from betas, and say which release you cite.
- Preserve the project's deployment target: confirm availability through sosumi, gate newer APIs with `if #available`/`@available`, and keep fallbacks for older OS versions. Availability checks cannot add APIs the build SDK lacks.
- Do not run its bundled scripts.

## Agents

Claude Code, Codex CLI, and Antigravity CLI (`agy`, for Gemini) share these instructions. Codex reads `~/.codex/AGENTS.md`; Antigravity reads `~/.gemini/GEMINI.md`. Claude Code's plugin selections and marketplaces are declared in Knapsack's settings; Codex manages its plugins locally through its app or CLI.

`make set-up/dotfiles` applies the settings and plugins declared in `~/Knapsack/dotfiles/merge/claude/settings.json` to `~/.claude/settings.json`. Put permanent exceptions for one Mac in `~/.claude/settings.machine.json`. Setup restores declared values, removes retired entries, and leaves unrelated app settings alone. It never copies app edits into the override file.

Shared instructions, profiles, and scripts are installed as independent local copies.
After changing Knapsack, run `make plan/dotfiles`, `make set-up/dotfiles`, and
`make check/dotfiles`. A pull runs setup by itself. App-owned projects, credentials, trust, downloaded skills,
and runtime hooks remain local to each Mac; never copy them into shared source.

`make set-up/agent-skills` installs the standalone `writing-prose-like-a-human` and `distill` skills into `~/.agents/skills/` (discovered by Codex and Antigravity); their corresponding Claude Code plugins are declared in the settings base.

### Gemini Through Antigravity

Use `agy` for Gemini work: delegate it as an Orca `antigravity` worker, run `agy` interactively, or run `agy -p "prompt"` for a single headless turn. Run `agy models` on the current Mac before selecting a model: access depends on its signed-in account. Pass the exact model ID with `--model`; if a requested model is unavailable, report that rather than substituting another. `agy -p /usage` reports quota without running a model turn.

Antigravity still reads `~/.gemini/GEMINI.md` and project `GEMINI.md` or `AGENTS.md` files. Its settings live in `~/.gemini/antigravity-cli/settings.json`; account state, projects, permissions, and trust stay local to each Mac. Workers and headless runs respect those permissions and can finish with denied tools, so check stderr and the result before claiming the requested work completed. See the [Antigravity headless reference](https://antigravity.google/docs/cli/headless/).

### Delegation

Delegate through Orca, which coordinates agents of every model family. An Orca worker takes implementation slices, reviews, long or parallel work, anything that needs its own worktree, and every task for another model family: Codex from Claude, Claude from Codex, or Gemini from either. The current runtime's native subagents take only quick read-only work whose sole output is a conclusion, such as a lookup or a digest of verbose test or log output. If a skill references another runtime's agent tool, translate the intent onto an Orca worker or the native mechanism and pass the agent instructions as prompt context.

This is an explicit standing request, including in Codex, to delegate bounded investigations, independent implementation slices, reviews, and verbose test or log analysis when doing so improves speed or context isolation. Run independent tasks in parallel when useful work can proceed alongside them. Keep quick edits, tightly coupled changes, architectural judgment, and tight user-iteration loops in the parent conversation.

A task contract includes the objective, relevant context, ownership boundary (files and scopes for edits), acceptance criteria, expected output, and appropriate verification command. Workers preserve peer changes, make no commits, and report consequential ambiguity instead of guessing. The parent owns integration, final judgment, and validation, but may delegate supporting architectural analysis and independent review. Give self-contained tasks fresh context; inherit prior turns only when the task depends on the discussion, since forking a whole conversation into a worker multiplies its cost.

#### Orca Workers

Load the `orchestration` skill before starting a worker and follow it; it owns starting, waking, messaging, and recovery. Use `orca-cli` to hand work off with nothing coming back. The task contract is the worker's spec. Every worker names the agent, model, and effort its class gets under Model and Effort below. An Orca worker is a top-level session, not a native route, so Codex takes the model ID rather than a route name:

```bash
orca orchestration worker-start --agent claude --model claude-opus-5-6 --effort high --worktree current --spec-file spec.md
orca orchestration worker-start --agent codex --model gpt-6.3-astra --effort medium --worktree current --spec-file spec.md
orca orchestration worker-start --agent antigravity --model gemini-4-neon-high --worktree current --spec-file spec.md
```

The examples show each harness's difficult pairing, which is what a cross-model second opinion gets. Antigravity carries effort in the model ID and takes no `--effort`. Workers share the current worktree unless parallel workers would edit the same files; give those `--worktree new-child`. Outside Orca, run the same pairing headlessly with `claude -p`, `codex exec`, or `agy -p`, and only when I ask for it or a workflow requires that agent.

#### Model and Effort

The point of delegating is the best output for the least usage. Usage is paid per finished task, not per token, and a worker's failure is paid for a second time at the parent's rates. The right route is the cheapest one whose mistakes would be caught before the parent builds on them. Prefer Fable 5.2 (`claude-fable-5-2`) and GPT-6.3 Astra (`gpt-6.3-astra`) as orchestrators when available; the current parent keeps orchestration and judgment. I often work directly with these models, so already running on one is no reason to spawn another.

Classify a task by what it needs, not by how much it matters. Two questions decide the class: how much the worker has to work out for itself, and whether a wrong or incomplete result would be caught cheaply, by a verification command or by the parent at a glance.

- **Mechanical** — nothing to work out; the instructions are exact: apply a described diff, rename, move code verbatim, run a command and report the outcome.
- **Scout** — find and report facts that have a definite answer, changing nothing: where something is defined, which files use it, what a log or test run says failed, what a document states.
- **Ordinary** — build a bounded slice to a clear contract whose verification command catches mistakes: implement a planned change, add tests to a stated specification. Most delegated implementation is ordinary.
- **Thorough** — bounded, but the worker must work something out or a miss would pass the check: fix a reproduced bug, a change with edge cases, open-ended exploration that informs a decision, an audit against written rules, diagnosing failing tests.
- **Difficult** — judgment with nothing to catch a wrong answer: a root-cause hunt without a reproduction, concurrency bugs, design review with tradeoffs, a defect-hunting review of a substantial change.

When two classes fit, these lines separate them. Work that changes nothing is scout, not mechanical. Reporting what a file, log, or command says is scout; explaining why is thorough. A review against written rules is thorough; a hunt for defects that no rule names is difficult. A comparison is thorough when the criteria are given and difficult when choosing them is the task.

| Class | Claude Code | Codex CLI |
| --- | --- | --- |
| Mechanical | `mechanical-worker` — `claude-sonnet-5-6`, `medium` | `mechanical_worker` — `gpt-6-luna`, `high` |
| Scout | `scout-worker` — `claude-sonnet-5-6`, `high` | `scout_worker` — `gpt-6-luna`, `high` |
| Ordinary | `ordinary-worker` — `claude-opus-5-6`, `medium` | `ordinary_worker` — `gpt-6.2-sol`, `medium` |
| Thorough | `thorough-worker` — `claude-opus-5-6`, `high` | `thorough_worker` — `gpt-6.2-sol`, `high` |
| Difficult | `difficult-worker` — `claude-opus-5-6`, `high` | `difficult_worker` — `gpt-6.3-astra`, `medium` |
| Deliberate deviation | per-call `model` and `effort` | `custom_worker` — explicit model and effort |

Model capability and reasoning effort are separate levers, and each tier has a band of effort worth paying for:

- **Small models** (GPT-6 Luna) cost a fraction of a workhorse per token, so they run at `high`. Give them only work whose result is easy to check. Neither Claude Code nor Antigravity uses a small model: Haiku 5.5 holds no route, Gemini 3.8 Flash is no longer listed in `agy`, and each harness's workhorse (Sonnet 5.6, Gemini Helium) takes mechanical work at `medium` and scout work at `high`.
- **Workhorse models** (GPT-6.2 Sol, Sonnet 5.6, Gemini Helium) still gain a lot from `medium` to `high`, for under twice the cost. `medium` is for work a check will catch and `high` for the rest. Above `high` the gains flatten, and the next model up is the better buy.
- **The strongest worker** (Opus 5.6; on Codex, Astra, because OpenAI has no model between Sol and Astra) takes the work where a miss is silent. Review and root-cause work fall apart at low effort, so it never runs below `medium`. On Claude Code, Opus also takes ordinary and thorough work: it finishes tasks efficiently enough that I use it wherever the worker has a decision to make. Gemini 4 Neon plays the same part on Antigravity.
- `xhigh` is a retry step, never a starting point. `max` and Codex's `ultra` (which delegates on its own) and `persistent` never reach a worker unless I ask for them.

When work is checkable, start on the cheaper route and escalate on failure; that costs less than starting high. For retries the classes form a ladder: mechanical or scout, then ordinary, thorough, and difficult. When a worker fails, read the failure before escalating, and change one lever per retry. One that stopped short or missed evidence keeps its model and gains one effort step, which from ordinary is the thorough route. A capability failure moves up to the next model on the ladder. On Claude Code, where ordinary, thorough, and difficult share Opus, every retry is an effort step: `medium`, `high`, then a per-call `xhigh`. One that reported ambiguity needs a better contract, not a better model. Do not turn one retry into a standing rule.

Fable 5.2 is never a default worker, and Astra never runs above `medium` by default. Delegate to Fable (per-call `model`: `fable`), or raise Astra's effort, only when I explicitly request it or after the difficult route has failed the same bounded task for a demonstrated capability reason, and state that reason in the task contract. On coding work, retry Opus 5.6 at `xhigh` before reaching for Fable: in Anthropic's 5.5 measurements Opus at `xhigh` already matched Fable at `high` for about half the cost, and Opus 5.6 widens that lead at the same price. A parent already running the difficult route's model delegates difficult work only for independence or context isolation; otherwise it keeps the work. This applies equally to Orca workers and native subagents.

**Codex CLI.** Every spawn selects an `agent_type` from the six routes and starts fresh with `fork_turns=none`. Codex 0.169 runs any other value, including a turn count, as a full-history fork, so the task contract has to carry the context. The pinned routes fix both model and effort, and the validator rejects a mismatch, so any deviation goes through `custom_worker` with explicit `model` and `reasoning_effort` and the reason in the task contract: the user named a model, a retry changes one lever, or a screenshot or computer-use subtask suits GPT-6.1 Terra (`gpt-6.1-terra`). `custom_worker` is the normal path for a considered deviation, not a rare one. Never set a global subagent model default; the routes carry the choice. Pass project auditor instructions as task context; their mandate is separate from the execution profile, and profiles change neither permissions nor verification ownership.

**Claude Code.** The five `*-worker` agents pin model and effort. Every other agent (Explore, Plan, general-purpose, plugin reviewers and auditors) keeps its own prompt and tools but runs on the parent's model unless its definition pins one, so on a Fable session an unrouted call lands on Fable, or on Opus for Explore. Pass both `model` and `effort` on each such call, chosen by the task's class: `sonnet` at `high` for lookups; `opus` at `medium` for ordinary work; `opus` at `high` for thorough work, including open-ended exploration and audits against written rules, for Plan, and for reviewers that hunt defects or judge design. The per-call `model` takes an alias (`haiku`, `sonnet`, `opus`, `fable`), not a model ID, and per-call `effort` requires Claude Code 2.1.292 or later. `fork` copies the whole conversation onto the parent's model and is for tasks the user asked to run that way. Use `haiku` only when I name it. Fable 5.2 requires Claude Code 2.1.321 or later. If the runtime cannot use a requested model, report that limitation rather than silently selecting an older one.

**Antigravity CLI.** `agy` has no pinned routes: its subagents choose a model tier (`flash`, `pro`, or `inherit`), not a model and effort. Choose the worker or session model by class instead: `gemini-helium-medium` for mechanical work, `gemini-helium-high` for scout work, `gemini-4-neon-medium` for ordinary, and `gemini-4-neon-high` for thorough, difficult, and second opinions, with `gemini-4-neon-xhigh` as the retry step. Neon is the preferred Gemini model; Gemini 4 Carbon (`gemini-4-carbon-{low,medium,high}`) is available by request only. If Neon is unavailable or `agy -p /usage` shows the account running short, use Gemini Helium (`gemini-helium`) at the same effort. Run Claude and GPT models through their own harnesses, not through `agy`.

Knapsack's optional `PreToolUse` validator rejects missing routes, inherited context, and model or effort values that conflict with a pinned route on supported Codex spawn calls. It cannot decide whether a task was classified correctly or force delegation. Orca workers are outside its reach, so name their model and effort from the table. If native profiles or hooks are unavailable, apply the table by hand and report that routing is unenforced; do not bypass a hook rejection. Installation and activation checks live in Knapsack's README under Codex Routing.

The evidence behind this table, and the steps for re-evaluating it when a model ships, live in Knapsack's `docs/agent-routing.md`. See the [Claude Code subagents documentation](https://code.claude.com/docs/en/sub-agents) and [Codex subagents documentation](https://learn.chatgpt.com/docs/agent-configuration/subagents) for runtime-specific behavior.

## Writing

### READMEs

READMEs are user-facing documentation, not file inventories. Edit the whole document, not just a section: sections in intuitive order, context before detail, progressive disclosure from common use to maintainer detail. Do not leave a README awkward, duplicative, stale, or harder to scan. Prefer useful information over fluff — concise, but complete enough to know what the project is, how to use it, and where to go next.

### Evaluation Scenarios

When writing or modifying evaluation scenarios, never put the exact API parameters, property names, or technical "answers" in the natural-language prompt. Write prompts as a real user would ("make it a checklist", not "set checklistEnabled: true") so the evaluation tests inference.

## Software Development Tenets

1. **Be pragmatic, not dogmatic.** We choose solutions based on maintainability and robustness rather than architectural purity. Complexity must justify itself with tangible benefits beyond novelty.
1. **Reduce cognitive load.** We optimize for developer understanding over technical sophistication. From naming to architecture to documentation, we make the right path obvious and incorrect paths difficult. A system that is easy to reason about is easier to maintain and extend.
1. **Push logic into types.** We use available type systems to make invalid states unrepresentable at compile time rather than catching errors at runtime. This prevents entire classes of bugs and makes code more self-documenting.
1. **Align with idiomatic platform patterns.** We leverage platform conventions and paradigms rather than inventing our own. This improves framework integration, makes code feel familiar to any domain developer, and ensures our software behaves as users expect.
1. **Invent empathetically.** When we must create abstractions, we minimize the learning curve by making solutions obvious, self-explanatory, and minimally intrusive. We respect that being forced to learn others' inventions can be frustrating.
1. **Build deliberately, import selectively.** We consider internal solutions before dependencies. Third-party code increases our surface area for bugs, security issues, and maintenance overhead. When a focused internal implementation meets our needs, we prefer it.
