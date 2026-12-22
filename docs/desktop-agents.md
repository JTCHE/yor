# Agents in Yor (Windows and Linux)

Yor lets the agents you already run, like Claude Code, Codex or Cursor, use the browser as it is, over the
[Model Context Protocol](https://modelcontextprotocol.io). It runs no model and calls no AI service itself. The tools, their
limits and what each may reach are those of Cra for Mac: [mcp.md](mcp.md) has them all. Here is what differs.

Open **Settings ▸ AI ▸ Agents** (or **Connect an Agent…** in the menu or the command bar) and click your agent. Yor writes itself
into that agent's own settings and turns on **Allow local agents to control Yor**, which is off until then. The first time an
agent calls, Yor asks whether to let it in.

| | Linux | Windows |
| --- | --- | --- |
| The program agents start | `yor-mcp`, beside Yor's library; an AppImage starts itself | `yor-mcp.exe` |
| Claude (chats and Cowork) | `~/.config/Claude/claude_desktop_config.json` | `%APPDATA%\Claude\claude_desktop_config.json`, or the Store app's own copy of that folder |
| VS Code | `~/.config/Code/User/mcp.json` | `%APPDATA%\Code\User\mcp.json` |
| The others | the same files in your home folder as on a Mac | the same |
| Where Yor listens | `mcp.sock` in the data folder, a Unix socket only you can open | a named pipe only you can open |
| The shell command | `~/.local/bin/yor` | `~\.local\bin\yor.cmd` |

**Copy MCP Configuration** gives the entry for any other agent:

    {"mcpServers": {"yor": {"command": "/opt/…/yor-mcp", "args": ["--mcp", "/home/you/.local/share/Cra/mcp.sock"]}}}

## Who gets in

- There is no port. A web page can't reach the server, whatever address it is given, nor can an extension or another computer.
- On Linux the socket is in your data folder with the mode 0600, and the kernel says whose program is at the other end. On
  Windows the pipe's rights name you alone, it refuses remote clients, and each end checks the account of the other.
- Yor tells an agent by where its program is on the disk, since neither system has a signature every program carries. A program you
  let in stays let in when another takes its place there. A helper that calls itself `yor-mcp` and isn't Yor's own is refused, and
  so is a program Yor can't identify (one in a container with processes of its own, for example).
- Any program of yours can already read your files. Letting an agent in is about the sites you are signed in to.
- Incognito windows stay out, and so do the profiles you uncheck.

## Working on it

`Services/MCP*.swift` are the Mac's files. `desktop/shell/Agents*.swift` stand in for the parts of the Mac app they use, and
`engine/chromium/cra_desktop/agents.cc` speaks the pages' DevTools protocol for them, inside the browser. Who asks is decided by
`MCPProcessChain` in CraCore. `scripts/test-desktop-shell.sh` talks to the server through the helper (`agents_client.py`), and
`desktop/tests/agents_test.mjs` does with the built browser.
