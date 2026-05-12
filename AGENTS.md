# AGENTS.md

## Purpose
- This repo provides a Docker-backed MCP server that exposes BlackArch tools to MCP clients.
- **Primary runtime entrypoint is `server.py`** (FastMCP). `main.py` is a separate FastAPI API and is not the MCP path used by repo configs.

## High-signal architecture
- MCP server implementation: `server.py`
  - Tools: `list_tools`, `check_tool`, `execute_tool`, `health_check`, `server_info`
  - Resources: `blackarch://tools/available`, `blackarch://tools/count`
- Container/runtime definition: `Dockerfile`
- Client config installer (source of truth for config shapes/paths): `add.sh`
- One-command deploy orchestration: `deploy_blackarch_mcp.sh`
- systemd HTTP service installer: `install_systemd_service.sh`

## Commands agents should actually use
- Build image:
  - `docker build -t blackarch-mcp-server:latest .`
- Optional targeted tool install at build time:
  - `docker build --build-arg BLACKARCH_EXTRA_PACKAGES="nmap sqlmap" -t blackarch-mcp-server:latest .`
- Install MCP entries into clients (preferred over manual edits):
  - `./add.sh --help`
  - `./add.sh --opencode` (single target)
  - `./add.sh --all` (all supported targets)
- Full local deployment flow (build + systemd + agent + client configs):
  - `./deploy_blackarch_mcp.sh`
  - `./deploy_blackarch_mcp.sh --dry-run`
- MCP handshake smoke test against container:
  - `python3 test_server_fixed.py`

## Transport + runtime quirks (easy to get wrong)
- Default MCP transport is **stdio** (`MCP_TRANSPORT=stdio`) in repo client configs and wrapper flows.
- systemd install script intentionally runs **streamable-http**:
  - `install_systemd_service.sh` sets `-e MCP_TRANSPORT=streamable-http` and maps host `${HOST_BIND}:${PORT}` to container `3001`.
- `server.py` chooses transport from env/CLI:
  - stdio default
  - HTTP only when `MCP_TRANSPORT=streamable-http` or `--transport streamable-http`

## Config/source-of-truth boundaries
- Prefer `add.sh`-generated configs over hand-editing.
- Client schema differs by target; examples verified in repo:
  - VS Code uses `servers` + `type: "stdio"` (`.vscode/mcp.json`)
  - Claude/Cursor/OpenCode/Cline/etc. use their own keys (`mcpServers`, `mcp`, `context_servers`, TOML sections for Codex)
- `mcp.json` in repo contains a machine-specific path (`/Users/ray/...`) and is not portable truth. Use `add.sh`/`opencode.json` patterns instead.

## Safety + protocol constraints
- `docker-wrapper.sh` must not write to stdout in stdio mode; stdout would corrupt MCP framing.
- Wrapper debug output goes to `/tmp/mcp_debug.log`.
- `execute_tool` is direct command execution inside container; treat as high-risk and keep arguments explicit.

## Testing and validation expectations
- Quick validation order for changes touching runtime/config:
  1. Rebuild image
  2. Regenerate/update target client config via `add.sh`
  3. Run `python3 test_server_fixed.py`
- If testing HTTP/systemd path, validate via:
  - `./install_systemd_service.sh status`
  - `./install_systemd_service.sh logs`

## Repo workflow notes for agents
- Ignore local editor/client config artifacts in commits (`.codex/`, `.cursor/`, `.vscode/`, `.mcp.json`, `opencode.json` are gitignored).
- `blackarch-operator.md` is a Claude agent definition; keep it aligned with available MCP tool names when changing server APIs.
