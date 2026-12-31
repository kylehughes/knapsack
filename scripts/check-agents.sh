#!/usr/bin/env bash
#===============================================================================
#  check-agents.sh — Verify the read-only shared coding-agent configuration
#
#  USAGE:
#    ./scripts/check-agents.sh
#    source ./scripts/check-agents.sh && check_agents REPO_ROOT USER_DIR
#===============================================================================

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"
source "$SCRIPT_DIR/lib/agent-mcp-servers.sh"

check_agents() {
    local repo_root="$1" user_dir="$2"
    local failed=0 missing_tools=0 entry name url tool
    local base overlay current expected gemini_label

    for tool in bash jq zsh; do
        if ! command -v "$tool" > /dev/null 2>&1; then
            log_error "Required tool missing: $tool"
            missing_tools=1
        fi
    done
    [[ "$missing_tools" -eq 0 ]] || return 2

    check_file_syntax "$repo_root/dotfiles/shared/config/zsh/functions/claude-fable" zsh || failed=1
    check_file_syntax "$repo_root/dotfiles/shared/claude/statusline.sh" bash || failed=1

    base="$repo_root/dotfiles/merge/claude/settings.json"
    if ! check_json_object "$base" "Claude settings base"; then
        failed=1
    elif ! check_claude_plugin_structure "$base" "Claude settings base"; then
        failed=1
    fi

    local instruction_overlay="$user_dir/.config/knapsack/instructions.machine.md"

    if command -v claude > /dev/null 2>&1; then
        log_step "Checking Claude Code"
        check_agent_instructions "$user_dir/.claude/CLAUDE.md" "$repo_root/dotfiles/shared/claude/CLAUDE.md" "$instruction_overlay" "Claude instructions" || failed=1
        check_agent_copy "$user_dir/.claude/statusline.sh" "$repo_root/dotfiles/shared/claude/statusline.sh" "Claude statusline" || failed=1
        check_agent_directory "$user_dir/.claude/agents" "$repo_root/dotfiles/shared/claude/agents" "Claude agents" || failed=1

        overlay="$user_dir/.claude/settings.machine.json"
        current="$user_dir/.claude/settings.json"
        if ! check_json_object "$overlay" "Claude settings overlay"; then
            failed=1
        elif ! check_claude_plugin_structure "$overlay" "Claude settings overlay"; then
            failed=1
        fi
        check_agent_isolated "$current" "Claude settings file" || failed=1
        if ! check_json_object "$current" "Claude settings file"; then
            failed=1
        elif ! check_claude_plugin_structure "$current" "Claude settings file"; then
            failed=1
        elif [[ -f "$overlay" ]] && [[ -f "$base" ]]; then
            # Applying declared settings again must preserve current settings.
            source "$repo_root/scripts/lib/claude-settings.sh"
            if ! expected="$(compose_claude_settings "$base" "$overlay")"; then
                log_error "Could not compose expected Claude settings"
                failed=1
            elif ! jq -e -s '
                length == 2 and (.[0] | type == "object") and
                (.[1] | type == "object") and (.[0] * .[1] == .[0])
            ' "$current" - > /dev/null 2>&1 <<< "$expected"; then
                log_error "Claude settings differ from declared values; run make set-up/dotfiles"
                failed=1
            else
                log_success "Claude settings match declared values"
            fi
        fi

        check_claude_mcp "$user_dir/.claude.json" || failed=1
    else
        log_skip "Claude Code not installed; skipping Claude checks"
    fi

    if command -v codex > /dev/null 2>&1; then
        log_step "Checking Codex"
        check_agent_instructions "$user_dir/.codex/AGENTS.md" "$repo_root/dotfiles/shared/codex/AGENTS.md" "$instruction_overlay" "Codex instructions" || failed=1
        check_agent_directory "$user_dir/.codex/agents" "$repo_root/dotfiles/shared/codex/agents" "Codex agents" || failed=1
        for entry in "${MCP_HTTP_SERVERS[@]}"; do
            name="${entry%%|*}"; url="${entry#*|}"
            check_codex_mcp "$name" "$url" || failed=1
        done
    else
        log_skip "Codex not installed; skipping Codex checks"
    fi

    gemini_label=""
    if command -v agy > /dev/null 2>&1; then
        gemini_label="Antigravity"
    elif command -v gemini > /dev/null 2>&1; then
        gemini_label="Gemini"
    fi
    if [[ -n "$gemini_label" ]]; then
        log_step "Checking $gemini_label"
        check_agent_instructions "$user_dir/.gemini/GEMINI.md" "$repo_root/dotfiles/shared/gemini/GEMINI.md" "$instruction_overlay" "$gemini_label instructions" || failed=1
    else
        log_skip "Antigravity and Gemini not installed; skipping instruction checks"
    fi

    [[ "$failed" -eq 0 ]]
}

check_file_syntax() {
    local file="$1" shell_name="$2"
    if [[ ! -f "$file" ]]; then log_error "Missing $shell_name script: $(basename "$file")"; return 1; fi
    if "$shell_name" -n "$file" > /dev/null 2>&1; then log_success "$(basename "$file") syntax is valid"; else log_error "$(basename "$file") has invalid $shell_name syntax"; return 1; fi
}

check_json_object() {
    local file="$1" label="$2"
    if [[ ! -f "$file" ]]; then log_error "$label is missing"; return 1; fi
    if jq -e -s 'length == 1 and (.[0] | type == "object")' "$file" > /dev/null 2>&1; then log_success "$label is a JSON object"; else log_error "$label must be a valid JSON object"; return 1; fi
}

check_agent_isolated() {
    local actual="$1" label="$2" ancestor="$1"
    # Check managed path components while permitting platform aliases above HOME.
    while [[ "$ancestor" != / && "$ancestor" != . ]]; do
        if [[ -L "$ancestor" ]]; then
            log_error "$label must be an isolated copy in real directories; run make set-up/dotfiles"
            return 1
        fi
        [[ "$ancestor" != "${user_dir:-/}" ]] || break
        ancestor="$(dirname "$ancestor")"
    done
}

check_agent_copy() {
    local actual="$1" expected="$2" label="$3" actual_mode expected_mode
    check_agent_isolated "$actual" "$label" || return 1
    if [[ ! -f "$actual" ]] || ! cmp -s "$actual" "$expected"; then
        log_error "$label copy is missing or differs; run make set-up/dotfiles"
        return 1
    fi
    # Repository aliases are materialized from their targets; compare target modes.
    actual_mode="$(stat -L -f %Lp "$actual" 2>/dev/null)" || actual_mode="$(stat -L -c %a "$actual")"
    expected_mode="$(stat -L -f %Lp "$expected" 2>/dev/null)" || expected_mode="$(stat -L -c %a "$expected")"
    if (( (8#$actual_mode & 0111) != (8#$expected_mode & 0111) )); then
        log_error "$label executable bits differ; run make set-up/dotfiles"
        return 1
    fi
    log_success "$label copy is correct"
}

check_agent_instructions() {
    local actual="$1" expected="$2" overlay="$3" label="$4" actual_mode expected_mode
    check_agent_isolated "$actual" "$label" || return 1
    check_agent_isolated "$overlay" "Agent instructions overlay" || return 1
    if [[ -e "$overlay" ]] && [[ ! -f "$overlay" ]]; then
        log_error "Agent instructions overlay must be a regular local file"
        return 1
    fi
    if [[ ! -f "$actual" ]] || ! (
        shopt -s extglob
        if [[ -f "$overlay" ]]; then
            overlay_text="$(<"$overlay")"
            overlay_text="${overlay_text##+([[:space:]])}"
            overlay_text="${overlay_text%%+([[:space:]])}"
        else
            overlay_text=""
        fi
        if [[ -n "$overlay_text" ]]; then
            base_text="$(<"$expected")"
            base_text="${base_text%%+([[:space:]])}"
            printf '%s\n\n## Machine-Local Instructions\n\n%s\n' "$base_text" "$overlay_text" | cmp -s "$actual" -
        else
            cmp -s "$actual" "$expected"
        fi
    ); then
        log_error "$label copy is missing or differs; run make set-up/dotfiles"
        return 1
    fi
    actual_mode="$(stat -L -f %Lp "$actual" 2>/dev/null)" || actual_mode="$(stat -L -c %a "$actual")"
    expected_mode="$(stat -L -f %Lp "$expected" 2>/dev/null)" || expected_mode="$(stat -L -c %a "$expected")"
    if (( (8#$actual_mode & 0111) != (8#$expected_mode & 0111) )); then
        log_error "$label executable bits differ; run make set-up/dotfiles"
        return 1
    fi
    log_success "$label copy is correct"
}

check_agent_directory() {
    local actual="$1" expected="$2" label="$3" entry failed=0
    check_agent_isolated "$actual" "$label" || return 1
    if [[ ! -d "$actual" ]]; then
        log_error "$label directory is missing; run make set-up/dotfiles"
        return 1
    fi
    # The repository owns its profiles; other local profiles remain independent.
    for entry in "$expected"/*; do
        [[ -f "$entry" ]] || continue
        check_agent_copy "$actual/$(basename "$entry")" "$entry" "$label $(basename "$entry")" || failed=1
    done
    [[ "$failed" -eq 0 ]]
}

check_claude_plugin_structure() {
    local file="$1" label="$2"
    if jq -e '
        (if has("enabledPlugins") then .enabledPlugins | type == "object" else true end) and
        (if has("extraKnownMarketplaces") then .extraKnownMarketplaces | type == "object" else true end)
    ' "$file" > /dev/null 2>&1; then
        log_success "$label plugin inventory has valid object structure"
    else
        log_error "$label plugin inventory fields must be objects when present"
        return 1
    fi
}

check_claude_mcp() {
    local config="$1" entry name url failed=0
    if ! check_json_object "$config" "Claude user configuration"; then return 1; fi
    for entry in "${MCP_HTTP_SERVERS[@]}"; do
        name="${entry%%|*}"; url="${entry#*|}"
        if jq -e --arg name "$name" --arg url "$url" '
            .mcpServers[$name] as $server |
            ($server | type == "object") and
            ($server.type == "http") and
            ($server.url == $url) and ($server.enabled != false)
        ' "$config" > /dev/null 2>&1; then
            log_success "Claude MCP $name is registered"
        else
            log_error "Claude MCP $name is missing, disabled, or has a different URL or transport; inspect it with Claude Code before changing it"
            failed=1
        fi
    done
    [[ "$failed" -eq 0 ]]
}

check_codex_mcp() {
    local name="$1" url="$2" output
    if ! output="$(codex mcp get "$name" --json 2>/dev/null)"; then
        log_error "Codex MCP $name is missing; inspect it with Codex before registering it"
        return 1
    fi
    if printf '%s' "$output" | jq -e -s --arg url "$url" '
        length == 1 and (.[0] | type == "object" and
            (.transport.type == "streamable_http") and (.transport.url == $url) and (.enabled != false))
    ' > /dev/null 2>&1; then
        log_success "Codex MCP $name is registered"
    else
        log_error "Codex MCP $name is disabled or has a different URL or transport; inspect it with Codex before changing it"
        return 1
    fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
    check_agents "$REPO_ROOT" "$HOME"
    exit $?
fi
