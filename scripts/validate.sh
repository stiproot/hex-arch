#!/bin/bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: bash scripts/validate.sh <repo-root>"
  exit 1
fi

REPO_ROOT="$1"
FAILURES=0

# Check .claude-plugin/marketplace.json
if [[ ! -f "$REPO_ROOT/.claude-plugin/marketplace.json" ]]; then
  echo "FAIL: .claude-plugin/marketplace.json not found"
  FAILURES=$((FAILURES + 1))
else
  if ! jq empty "$REPO_ROOT/.claude-plugin/marketplace.json" 2>/dev/null; then
    echo "FAIL: .claude-plugin/marketplace.json is not valid JSON"
    FAILURES=$((FAILURES + 1))
  else
    MARKETPLACE_NAME=$(jq -r '.name' "$REPO_ROOT/.claude-plugin/marketplace.json" 2>/dev/null || echo "")
    if [[ -z "$MARKETPLACE_NAME" ]]; then
      echo "FAIL: .claude-plugin/marketplace.json has empty or missing .name"
      FAILURES=$((FAILURES + 1))
    fi

    PLUGINS_ARRAY=$(jq -r '.plugins' "$REPO_ROOT/.claude-plugin/marketplace.json" 2>/dev/null || echo "null")
    if [[ "$PLUGINS_ARRAY" == "null" ]] || [[ "$(echo "$PLUGINS_ARRAY" | jq 'length')" -eq 0 ]]; then
      echo "FAIL: .claude-plugin/marketplace.json has empty or missing .plugins array"
      FAILURES=$((FAILURES + 1))
    else
      for i in $(seq 0 $(($(echo "$PLUGINS_ARRAY" | jq 'length') - 1))); do
        PLUGIN_NAME=$(echo "$PLUGINS_ARRAY" | jq -r ".[$i].name" 2>/dev/null || echo "")
        PLUGIN_SOURCE=$(echo "$PLUGINS_ARRAY" | jq -r ".[$i].source" 2>/dev/null || echo "")

        if [[ -z "$PLUGIN_NAME" ]]; then
          echo "FAIL: Plugin at index $i has empty or missing .name"
          FAILURES=$((FAILURES + 1))
        fi

        if [[ -z "$PLUGIN_SOURCE" ]]; then
          echo "FAIL: Plugin at index $i has empty or missing .source"
          FAILURES=$((FAILURES + 1))
        fi

        if [[ -n "$PLUGIN_SOURCE" && ! -d "$REPO_ROOT/$PLUGIN_SOURCE" ]]; then
          echo "FAIL: Plugin source directory does not exist: $PLUGIN_SOURCE"
          FAILURES=$((FAILURES + 1))
        fi
      done
    fi
  fi
fi

# Check each plugin's .claude-plugin/plugin.json
PLUGIN_COUNT=0
if [[ -d "$REPO_ROOT/plugins" ]]; then
  for plugin_dir in "$REPO_ROOT/plugins"/*/; do
    plugin_name=$(basename "$plugin_dir")
    plugin_json="$plugin_dir.claude-plugin/plugin.json"

    if [[ ! -f "$plugin_json" ]]; then
      echo "FAIL: Plugin $plugin_name missing .claude-plugin/plugin.json"
      FAILURES=$((FAILURES + 1))
      continue
    fi

    if ! jq empty "$plugin_json" 2>/dev/null; then
      echo "FAIL: .claude-plugin/plugin.json in plugin $plugin_name is not valid JSON"
      FAILURES=$((FAILURES + 1))
      continue
    fi

    PLUGIN_NAME=$(jq -r '.name' "$plugin_json" 2>/dev/null || echo "")
    if [[ -z "$PLUGIN_NAME" ]]; then
      echo "FAIL: Plugin $plugin_name has empty or missing .name in plugin.json"
      FAILURES=$((FAILURES + 1))
    fi

    VERSION=$(jq -r '.version' "$plugin_json" 2>/dev/null || echo "")
    if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      echo "FAIL: Plugin $plugin_name has invalid version format: $VERSION"
      FAILURES=$((FAILURES + 1))
    fi

    # Check marketplace entry name matches plugin.json name
    MARKETPLACE_PLUGIN_NAME=$(jq -r ".plugins[] | select(.source | contains(\"$plugin_name\")) | .name" "$REPO_ROOT/.claude-plugin/marketplace.json" 2>/dev/null || echo "")
    if [[ -n "$MARKETPLACE_PLUGIN_NAME" && "$MARKETPLACE_PLUGIN_NAME" != "$PLUGIN_NAME" ]]; then
      echo "FAIL: Plugin $plugin_name name mismatch between marketplace.json ($MARKETPLACE_PLUGIN_NAME) and plugin.json ($PLUGIN_NAME)"
      FAILURES=$((FAILURES + 1))
    fi

    PLUGIN_COUNT=$((PLUGIN_COUNT + 1))
  done
fi

# Check each plugin has at least one of commands/, skills/, agents/, hooks/
for plugin_dir in "$REPO_ROOT/plugins"/*/; do
  plugin_name=$(basename "$plugin_dir")
  has_content=0

  if [[ -d "$plugin_dir/commands" ]]; then
    has_content=$((has_content + 1))
  fi
  if [[ -d "$plugin_dir/skills" ]]; then
    has_content=$((has_content + 1))
  fi
  if [[ -d "$plugin_dir/agents" ]]; then
    has_content=$((has_content + 1))
  fi
  if [[ -d "$plugin_dir/hooks" ]]; then
    has_content=$((has_content + 1))
  fi

  if [[ $has_content -eq 0 ]]; then
    echo "FAIL: Plugin $plugin_name has no commands/, skills/, agents/, or hooks/ directory"
    FAILURES=$((FAILURES + 1))
  fi
done

# Check SKILL.md frontmatter
for skill_file in "$REPO_ROOT/plugins"/*/skills/*/SKILL.md; do
  if [[ -f "$skill_file" ]]; then
    if ! head -1 "$skill_file" | grep -q "^---$"; then
      echo "FAIL: $skill_file does not start with --- frontmatter"
      FAILURES=$((FAILURES + 1))
      continue
    fi

    if ! grep -q "^name:" "$skill_file"; then
      echo "FAIL: $skill_file missing name: in frontmatter"
      FAILURES=$((FAILURES + 1))
    fi

    if ! grep -q "^description:" "$skill_file"; then
      echo "FAIL: $skill_file missing description: in frontmatter"
      FAILURES=$((FAILURES + 1))
    fi
  fi
done

# Check commands .md files for description frontmatter
for cmd_file in "$REPO_ROOT/plugins"/*/commands/*.md; do
  if [[ -f "$cmd_file" ]]; then
    if ! head -3 "$cmd_file" | grep -q "^description:"; then
      echo "FAIL: $cmd_file missing description: frontmatter"
      FAILURES=$((FAILURES + 1))
    fi
  fi
done

if [[ $FAILURES -gt 0 ]]; then
  exit 1
fi

echo "PASS: $PLUGIN_COUNT plugin(s) valid"
exit 0
