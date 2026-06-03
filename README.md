# opencode-lazy-mcp

Lazy-loading MCP proxy setup for [OpenCode](https://opencode.ai). Lets you configure multiple MCP servers that only start when their tools are first used — keeping OpenCode startup fast.

## Prerequisites

- [Go](https://go.dev/dl/) (1.21 or later recommended)
- [OpenCode](https://opencode.ai) installed and configured

## Install

```bash
git clone https://github.com/jasonmj/opencode-lazy-mcp opencode-lazy-mcp
cd opencode-lazy-mcp
./setup.sh
```

The script will:
1. Build `mcp-proxy` and `structure_generator` from source via `go install`
2. Write `~/.config/opencode/lazy-mcp.json` from the template
3. Generate the tool hierarchy at `~/.config/opencode/mcp_hierarchy/`
4. Print a JSON snippet to add to your `opencode.json`

## Configure OpenCode

Open (or create) `~/.config/opencode/opencode.json` and add the printed snippet under the `"mcp"` key. For example:

```json
{
  "mcp": {
    "lazy": {
      "type": "local",
      "command": ["/path/to/go/bin/mcp-proxy", "-config", "/home/you/.config/opencode/lazy-mcp.json"],
      "environment": {
        "SHORTCUT_API_TOKEN": "<your Shortcut API token>"
      }
    }
  }
}
```

> `setup.sh` prints the exact snippet with correct absolute paths for your system — copy from there, not this example.

Restart OpenCode after editing `opencode.json`.

## Tokens

Tokens are passed as environment variables via the `environment` block in `opencode.json`. Add a key for each service you enable. The Shortcut token can be found at: https://app.shortcut.com/settings/account/api-tokens

To populate the tool hierarchy, export your tokens before running setup:

```bash
SHORTCUT_API_TOKEN=<token> ./setup.sh
```

## Adding More MCP Servers

> `lazy-mcp.json.tmpl` is the source-controlled template in this repo. `setup.sh` materializes it to `~/.config/opencode/lazy-mcp.json` on each run. Always edit the template, never the generated file.

1. Open `lazy-mcp.json.tmpl` in this repo
2. Copy the `shortcut` block and adjust `command`, `args`, and `env` for your new server
3. Add the token to the `environment` block in `opencode.json`
4. Re-run `./setup.sh` to regenerate the hierarchy

Example (adding Sentry):

```json
"sentry": {
  "transportType": "stdio",
  "command": "npx",
  "args": ["-y", "@sentry/mcp-server@latest", "--host=sentry.io"],
  "env": {
    "SENTRY_AUTH_TOKEN": "${SENTRY_AUTH_TOKEN}"
  },
  "options": {
    "lazyLoad": true
  }
}
```

Then add `"SENTRY_AUTH_TOKEN": "<your token>"` to the `environment` block in `opencode.json`.

## Re-running After Config Changes

After editing `lazy-mcp.json.tmpl` or updating the pinned commit in `setup.sh`:

```bash
./setup.sh
```

The script is idempotent — it skips rebuilding binaries unless you pass `--force`:

```bash
./setup.sh --force
```

## How It Works

`mcp-proxy` is a proxy that sits between OpenCode and your MCP servers. It reads `lazy-mcp.json`, which lists all configured servers with `"lazyLoad": true`. Each server only starts its subprocess when OpenCode first calls one of its tools.

The `structure_generator` pre-builds a JSON hierarchy of all available tools, which `mcp-proxy` uses to expose tool metadata to OpenCode before any server is started.

Source: [voicetreelab/lazy-mcp](https://github.com/voicetreelab/lazy-mcp)
