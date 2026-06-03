#!/usr/bin/env bash
# setup.sh — Install the lazy-mcp proxy for OpenCode.
# Prerequisites: go (https://go.dev/dl/)
# Usage: ./setup.sh [--force]
#
# What this does:
#   1. Builds mcp-proxy and structure_generator via go install
#   2. Materializes lazy-mcp.json from the template
#   3. Runs structure_generator to build the tool hierarchy
#   4. Prints the JSON snippet to add to your opencode.json

set -euo pipefail

PINNED_COMMIT="44abd4d468a4e7ae99380c4ecb43ff4e64f2d0d2"
REPO="github.com/voicetreelab/lazy-mcp"
CONFIG_DIR="${HOME}/.config/opencode"
LAZY_MCP_CONFIG="${CONFIG_DIR}/lazy-mcp.json"
HIERARCHY_DIR="${CONFIG_DIR}/mcp_hierarchy"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/lazy-mcp.json.tmpl"
FORCE=0

for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    *) echo "Unknown argument: $arg" >&2; exit 1 ;;
  esac
done

# ── 1. Prerequisites ────────────────────────────────────────────────────────
if ! command -v go >/dev/null 2>&1; then
  echo "Error: 'go' not found. Install Go from https://go.dev/dl/ and ensure it is on your PATH." >&2
  exit 1
fi

GO_VERSION=$(go version | awk '{print $3}')
echo "Using Go: ${GO_VERSION}"

GOPATH="$(go env GOPATH)"
BIN_DIR="${GOPATH}/bin"

# ── 2. Build binaries ────────────────────────────────────────────────────────
MCP_PROXY_BIN="${BIN_DIR}/mcp-proxy"
STRUCTURE_GEN_BIN="${BIN_DIR}/structure_generator"

build_binary() {
  local pkg="$1"
  local name="$2"
  local bin="$3"

  if [[ -x "$bin" && "$FORCE" -eq 0 ]]; then
    echo "Binary already present: ${bin} (use --force to rebuild)"
  else
    echo "Building ${name} from ${REPO}@${PINNED_COMMIT} ..."
    go install "${REPO}/${pkg}@${PINNED_COMMIT}"
    echo "Built: ${bin}"
  fi
}

build_binary "cmd/mcp-proxy" "mcp-proxy" "$MCP_PROXY_BIN"

# structure_generator installs as 'cmd' — rename if needed
CMD_BIN="${BIN_DIR}/cmd"
if [[ -x "$STRUCTURE_GEN_BIN" && "$FORCE" -eq 0 ]]; then
  echo "Binary already present: ${STRUCTURE_GEN_BIN} (use --force to rebuild)"
else
  echo "Building structure_generator from ${REPO}/structure_generator/cmd@${PINNED_COMMIT} ..."
  go install "${REPO}/structure_generator/cmd@${PINNED_COMMIT}"
  if [[ -x "$CMD_BIN" && ! -x "$STRUCTURE_GEN_BIN" ]]; then
    mv "$CMD_BIN" "$STRUCTURE_GEN_BIN"
    echo "Renamed cmd -> structure_generator"
  fi
  echo "Built: ${STRUCTURE_GEN_BIN}"
fi

# ── 3. Materialize config ─────────────────────────────────────────────────────
mkdir -p "$CONFIG_DIR" "$HIERARCHY_DIR"

if [[ ! -f "$TEMPLATE" ]]; then
  echo "Error: template not found at ${TEMPLATE}" >&2
  exit 1
fi

sed "s|__HIERARCHY_PATH__|${HIERARCHY_DIR}|g" "$TEMPLATE" > "$LAZY_MCP_CONFIG"
echo "Wrote config: ${LAZY_MCP_CONFIG}"

# ── 4. Generate tool hierarchy ────────────────────────────────────────────────
echo "Generating tool hierarchy ..."
if "$STRUCTURE_GEN_BIN" -config "$LAZY_MCP_CONFIG" -output "$HIERARCHY_DIR"; then
  echo "Hierarchy generated: ${HIERARCHY_DIR}"
else
  echo "Warning: structure_generator failed. Hierarchy may be stale." >&2
fi

# ── 5. Print opencode.json snippet ───────────────────────────────────────────
cat <<EOF

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  Setup complete! Add the following to your opencode.json under "mcp":
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    "lazy": {
      "type": "local",
      "command": ["${MCP_PROXY_BIN}", "-config", "${LAZY_MCP_CONFIG}"],
      "environment": {
        "SHORTCUT_API_TOKEN": "<your Shortcut API token>"
      }
    }

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  opencode.json is typically at: ~/.config/opencode/opencode.json
  After editing opencode.json, restart OpenCode for changes to take effect.
  To add more MCP servers, edit ${LAZY_MCP_CONFIG} then re-run ./setup.sh
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

EOF
