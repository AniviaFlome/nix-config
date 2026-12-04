# Global Agent Rules

## agent-workspace MCP

- When starting a workspace with `agent-workspace` (`workspace_start` or `workspace_open_profile`), always pass `session: { "backend": "kwin" }` to use the native Wayland backend unless X11 or another backend is explicitly requested.
