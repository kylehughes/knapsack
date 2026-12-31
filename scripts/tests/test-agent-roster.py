#!/usr/bin/env python3
"""Tests that documented agent rosters, examples, symlinks, and instruction budgets stay in sync."""

import json
import os
import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
CLAUDE_AGENTS = ROOT / "dotfiles/shared/claude/agents"
CLAUDE_SETTINGS = ROOT / "dotfiles/merge/claude/settings.json"
CODEX_AGENTS = ROOT / "dotfiles/shared/codex/agents"
POLICY = ROOT / "dotfiles/shared/claude/CLAUDE.md"
REPO_INSTRUCTIONS = ROOT / "CLAUDE.md"
ROUTING_GUIDE = ROOT / "docs/agent-routing.md"
README = ROOT / "README.md"

# A pinned route cell names a route, then its model and effort: `route` — `model`, `effort`.
ROUTE_CELL = re.compile(r"^`([a-z]+[-_]worker)`\s*—\s*`([^`]+)`,\s*`([^`]+)`$")
MODEL_CELL = re.compile(r"^`([a-z0-9.-]+)-(low|medium|high|xhigh|max)`$")
# A default above high is the costliest lever; it is a retry step, never a pin.
PINNABLE_EFFORTS = ("low", "medium", "high")
# Keep instruction files well below Codex's 32 KiB combined ceiling and Antigravity's 24 KB per-file cap.
MAX_GLOBAL_INSTRUCTION_BYTES = 8000
MAX_REPO_INSTRUCTION_BYTES = 8000
REQUIRED_SYMLINKS = {
    "AGENTS.md": "CLAUDE.md",
    "GEMINI.md": "CLAUDE.md",
    "dotfiles/shared/codex/AGENTS.md": "../claude/CLAUDE.md",
    "dotfiles/shared/gemini/GEMINI.md": "../claude/CLAUDE.md",
}


def claude_routes():
    """Return {class_name: (route, model, effort)} from Claude Code agent frontmatter."""
    routes = {}
    for path in sorted(CLAUDE_AGENTS.glob("*-worker.md")):
        frontmatter = path.read_text().split("---\n")[1]
        fields = dict(re.findall(r"^([A-Za-z]+): (.+)$", frontmatter, re.MULTILINE))
        name = fields["name"]
        task_class = name[:-len("-worker")]
        routes[task_class] = (name, fields.get("model"), fields.get("effort"))
    return routes


def codex_routes():
    """Return {class_name: (route, model, effort)} for Codex roles that pin both."""
    routes = {}
    for path in sorted(CODEX_AGENTS.glob("*-worker.toml")):
        fields = dict(re.findall(r'^([a-z_]+) = "([^"\n]*)"$', path.read_text(), re.MULTILINE))
        if "model" in fields:
            name = fields["name"]
            task_class = name[:-len("_worker")]
            routes[task_class] = (name, fields["model"], fields["model_reasoning_effort"])
    return routes


def parse_roster_rows(path, expected_classes):
    """Parse markdown table rows for the five task classes across all three harnesses."""
    rows = {}
    header_columns = None
    for raw_line in path.read_text().splitlines():
        line = raw_line.strip()
        if not line.startswith("|") or not line.endswith("|"):
            header_columns = None
            continue
        cells = [cell.strip() for cell in line.strip("|").split("|")]
        if set(cells) >= {"Class", "Claude Code", "Codex CLI", "Antigravity CLI"}:
            header_columns = {name: index for index, name in enumerate(cells)}
            continue
        if header_columns is None or all(set(cell) <= {"-", ":"} for cell in cells):
            continue
        task_class = cells[header_columns["Class"]].lower()
        if task_class not in expected_classes:
            continue
        claude_match = ROUTE_CELL.match(cells[header_columns["Claude Code"]])
        codex_match = ROUTE_CELL.match(cells[header_columns["Codex CLI"]])
        agy_cell = cells[header_columns["Antigravity CLI"]]
        agy_match = MODEL_CELL.match(agy_cell)
        rows[task_class] = {
            "claude": claude_match.groups() if claude_match else None,
            "codex": codex_match.groups() if codex_match else None,
            "antigravity": (agy_cell.strip("`"), agy_match.group(2)) if agy_match else None,
        }
    return rows


class AgentRosterTests(unittest.TestCase):
    def setUp(self):
        self.claude = claude_routes()
        self.codex = codex_routes()
        self.classes = set(self.claude)

    def test_claude_agents_pin_a_model_and_a_default_effort(self):
        self.assertTrue(self.claude)
        for path in sorted(CLAUDE_AGENTS.glob("*-worker.md")):
            task_class = path.stem[:-len("-worker")]
            with self.subTest(agent=path.name):
                self.assertIn(task_class, self.claude)
                route, model, effort = self.claude[task_class]
                self.assertEqual(route, path.stem)
                self.assertTrue(model)
                self.assertIn(effort, PINNABLE_EFFORTS)

    def test_both_harnesses_route_the_same_classes(self):
        self.assertEqual(set(self.claude), set(self.codex))

    def test_documented_rosters_match_profiles_and_antigravity_by_class(self):
        parsed = {}
        for document in (POLICY, ROUTING_GUIDE, README):
            rows = parse_roster_rows(document, self.classes)
            parsed[document.name] = rows
            with self.subTest(document=document.name):
                self.assertEqual(set(rows), self.classes)
            for task_class in sorted(self.classes):
                row = rows[task_class]
                with self.subTest(document=document.name, task_class=task_class):
                    self.assertEqual(row["claude"], self.claude[task_class])
                    self.assertEqual(row["codex"], self.codex[task_class])
                    self.assertIsNotNone(row["antigravity"], f"invalid Antigravity cell for {task_class}")
                    _, agy_effort = row["antigravity"]
                    self.assertIn(agy_effort, PINNABLE_EFFORTS)

        policy_agy = {cls: parsed[POLICY.name][cls]["antigravity"][0] for cls in self.classes}
        for document in (ROUTING_GUIDE, README):
            doc_agy = {cls: parsed[document.name][cls]["antigravity"][0] for cls in self.classes}
            with self.subTest(document=document.name):
                self.assertEqual(doc_agy, policy_agy)

    def test_claude_descriptions_name_the_pinned_effort(self):
        for path in sorted(CLAUDE_AGENTS.glob("*-worker.md")):
            task_class = path.stem[:-len("-worker")]
            with self.subTest(agent=path.name):
                description = re.search(r"^description: (.+)$", path.read_text(), re.MULTILINE).group(1)
                self.assertIn(f"{self.claude[task_class][2]} effort)", description)

    def test_orca_examples_show_all_three_difficult_pairings(self):
        policy = POLICY.read_text()
        _, claude_model, claude_effort = self.claude["difficult"]
        _, codex_model, codex_effort = self.codex["difficult"]
        agy_difficult = parse_roster_rows(POLICY, self.classes)["difficult"]["antigravity"][0]

        self.assertIn(f"--agent claude --model {claude_model} --effort {claude_effort} ", policy)
        self.assertIn(f"--agent codex --model {codex_model} --effort {codex_effort} ", policy)
        agy_line = f"--agent antigravity --model {agy_difficult} "
        self.assertIn(agy_line, policy)
        for line in policy.splitlines():
            if "--agent antigravity " in line:
                self.assertNotIn("--effort", line)

    def test_instruction_files_stay_within_size_budgets(self):
        self.assertLessEqual(len(POLICY.read_bytes()), MAX_GLOBAL_INSTRUCTION_BYTES)
        self.assertLessEqual(len(REPO_INSTRUCTIONS.read_bytes()), MAX_REPO_INSTRUCTION_BYTES)

    def test_claude_subagent_fallback_matches_ordinary_route(self):
        settings = json.loads(CLAUDE_SETTINGS.read_text())
        _, ordinary_model, _ = self.claude["ordinary"]
        self.assertEqual(settings.get("env", {}).get("CLAUDE_CODE_SUBAGENT_MODEL"), ordinary_model)

    def test_instruction_symlinks_exist_with_expected_targets(self):
        for relative, expected_target in REQUIRED_SYMLINKS.items():
            path = ROOT / relative
            with self.subTest(symlink=relative):
                self.assertTrue(path.is_symlink(), f"{relative} must be a symlink")
                self.assertEqual(os.readlink(path), expected_target)


if __name__ == "__main__":
    unittest.main()
