#!/usr/bin/env bash
#===============================================================================
#  set-up-agent-skills.sh — Install Knapsack's standalone agent skills
#
#  USAGE:
#    ./scripts/set-up-agent-skills.sh
#
#  Installs standalone agent skills into ~/.agents/skills/ through the Agent
#  Skills CLI (https://github.com/vercel-labs/skills, invoked as `npx skills`).
#  Codex and Antigravity discover skills from ~/.agents/skills/; their
#  corresponding Claude Code plugins are declared in Knapsack's merged settings
#  base. Re-running is safe: the skills CLI reinstalls or updates each skill in
#  place.
#
#  EXIT CODES:
#    0  success
#    2  missing dependency (npx)
#
#  AUTHOR:      Kyle Hughes <kyle@kylehugh.es>
#  LICENSE:     MIT
#===============================================================================

set -euo pipefail

source "$(dirname "$0")/lib/common.sh"

# --- Explicitly Managed Agent Skills ---
#
# Standalone skills to install, as "repo|skill" pairs.

AGENT_SKILLS=(
    # Keep these standalone skills aligned with Claude Code's corresponding
    # plugin declarations in the merged settings base.
    "kylehughes/writing-prose-like-a-human-for-agents|writing-prose-like-a-human"
    "kylehughes/distillation-for-agents|distill"
)

# --- Main ---

log_step "Installing shared agent skills"

if ! command -v npx &> /dev/null; then
    log_error "npx is required for the skills CLI; install node via mise or Homebrew"
    exit 2
fi

# Preserve legacy skill directories before allowing the CLI to write local state.
python3 -B "$(dirname "$0")/manage-dotfiles.py" prepare-skills

for entry in "${AGENT_SKILLS[@]}"; do
    repo="${entry%%|*}"
    skill="${entry#*|}"

    npx -y skills add "$repo" -g -a codex -s "$skill" -y
    log_success "Installed $skill from $repo"
done

log_success "Agent skill setup complete"
