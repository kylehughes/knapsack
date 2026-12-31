# Knapsack

Personal macOS dotfiles and shared configuration for Claude Code, Codex CLI, Antigravity CLI, and Orca. `AGENTS.md` and `GEMINI.md` at the repo root symlink here. This repository is **public** and syncs across multiple Macs (personal and work): never commit secrets, employer details, host-specific state, or machine-only settings. `README.md` is the user guide; this file covers how to change Knapsack safely.

## Commands

| Scope | Command | Purpose |
| --- | --- | --- |
| Hermetic tests | `make check/repository` | Source policy and all fixture tests (`dotfiles`, `agents`, `shell-functions`, `orca`). CI runs this. |
| Hermetic tests | `make test/dotfiles`, `test/agents`, `test/shell-functions`, `test/orca` | Run individual fixture suites without touching `~`. |
| Read-only Mac checks | `make plan/dotfiles` | Preview dotfile install/update/conflict actions. |
| Read-only Mac checks | `make check/dotfiles`, `check/agents`, `check/codex-routing`, `check/orca` | Verify installed copies, agent config, Codex routing eligibility, and live Orca settings. |
| Live setup | `make set-up/dotfiles`, `set-up/codex-routing` | Install dotfile copies; register Codex native role routes (`set-up/codex-routing` runs `set-up/dotfiles`). |
| Live setup | `make set-up/orca`, `capture/orca` | Patch or capture Orca `.settings`. **Orca must be quit**; skips cleanly while running (use `make test/orca` inside Orca). |
| Live setup | `make set-up/agent-skills`, `set-up/mcp-servers`, `set-up/repository-hook`, `set-up/performance` | Install standalone skills, register MCP servers, install Git hooks, or apply opt-in `sudo` macOS tuning. |

Run `make help` for the full target list.

## Ownership and Isolation

| Source | Installed As |
| --- | --- |
| `dotfiles/shared/claude/CLAUDE.md` | Composed with optional `~/.config/knapsack/instructions.machine.md` (seeded empty, untracked) into `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, and `~/.gemini/GEMINI.md` |
| `dotfiles/shared/<path>` | Independent copy at `~/.<path>` |
| `dotfiles/seed/<path>` | Created at `~/.<path>` only when absent; never updated or retired |
| `dotfiles/merge/claude/settings.json` | Reconciles declared keys/plugins into `~/.claude/settings.json` with `~/.claude/settings.machine.json` |
| `dotfiles/merge/codex/hooks.json` | Reconciles only Knapsack's `validate-agent-route.py` handler into `~/.codex/hooks.json`, preserving local hooks |
| `dotfiles/merge/orca/settings.json` | Patches `.settings` in active `orca-data.json` with `~/.orca/settings.machine.json` (checked against public denylist) |

- **Stage new shared files first:** `scripts/manage-dotfiles.py` discovers `dotfiles/shared/` and `dotfiles/seed/` via `git ls-files`, so untracked files are invisible to `plan`/`set-up` until `git add`ed.
- **Edit source, never targets:** Installed copies are tracked by SHA-256 in `~/.local/state/knapsack/`. Local edits report conflicts rather than overwriting. Never copy runtime state, credentials, trust, caches, downloaded skills, or `~/.local/state/knapsack/` into tracked source, and never delete unknown symlinks or local state to make setup pass.
- **Merged settings semantics:** Objects merge recursively; arrays (`permissions.allow`, hook event arrays, `terminalQuickCommands`) replace whole. Claude setup enforces declared entries, retires removed declared entries, leaves unrelated app settings alone, and never writes app edits into `settings.machine.json`. Put permanent per-Mac overrides in the `.machine.json` overlay.
- **Allowed source symlinks:** Only `dotfiles/shared/codex/AGENTS.md` and `dotfiles/shared/gemini/GEMINI.md` (`-> ../claude/CLAUDE.md`) plus repo-root `AGENTS.md` and `GEMINI.md` (`-> CLAUDE.md`). `scripts/check-repository.py` rejects all other source symlinks.
- **Legacy symlink machines:** Installations still using pre-Stage-2 symlinks must migrate at the pinned revision in `docs/dotfile-migration.md` before pulling.

## Agent Instructions and Routes

- `dotfiles/shared/claude/CLAUDE.md` installs to `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, and `~/.gemini/GEMINI.md` (appending non-empty `~/.config/knapsack/instructions.machine.md` per Mac) and loads in every session and worker. Keep it runtime-neutral outside labeled per-CLI bullets, include only guidance that applies across repositories, and stay under the byte ceiling enforced by `scripts/tests/test-agent-roster.py`. Put Knapsack upkeep here and routing evidence/rationale in `docs/agent-routing.md`.
- Claude and Codex models and efforts are pinned **only** in `dotfiles/shared/claude/agents/*-worker.md` and `dotfiles/shared/codex/agents/*-worker.toml` (with `env.CLAUDE_CODE_SUBAGENT_MODEL` in `dotfiles/merge/claude/settings.json` kept in sync by `make test/agents`). Follow `docs/agent-routing.md` ("When a Model Ships" / "Changing a Route") instead of editing model names in place; `make test/agents` enforces exact agreement across the profiles and the three roster tables (`dotfiles/shared/claude/CLAUDE.md`, `docs/agent-routing.md`, `README.md`).
- Keep standalone skills in `scripts/set-up-agent-skills.sh` (`~/.agents/skills/` for Codex and Antigravity) aligned with their Claude Code plugin entries in `dotfiles/merge/claude/settings.json`. Codex plugins are managed locally in Codex; shared MCP servers live in `scripts/lib/agent-mcp-servers.sh`.

## Pull Requests and Deployment

- `master` is protected (including for admins): every change goes through a PR with `Repository checks` passing against the current base, merged with a merge commit.
- **Merging deploys to every Mac:** `post-merge` and `post-rewrite` Git hooks run `make set-up/codex-routing` (which includes `set-up/dotfiles`, not `set-up/orca`) on `git pull`, and report setup failures without failing the pull. Before merging, run `make check/repository` and `make plan/dotfiles` to confirm only intended changes install. After merging, sync `master` locally and run `make check/dotfiles` and `make check/agents`.

## Conventions

- **Naming:** Lowercase directories; kebab-case scripts using `set-up` as the verb (`set-up-dotfiles.sh`).
- **Shell functions:** Autoloaded executable zsh files named `tool-action` in `dotfiles/shared/config/zsh/functions/` (`chmod +x`); add user-facing functions to the `README.md` table. Local-only overrides belong in `~/.config/zsh/functions-local/`.
- **Scripts & comments:** Complete sentences with periods explaining *why*, not *what*; `--- Section Name ---` headers; for scripts with CLI options or multiple failure modes, follow the extended header in `scripts/set-up-agent-skills.sh`.
- **Theme:** Terminal apps share the purple Gengar palette documented in `README.md`.
