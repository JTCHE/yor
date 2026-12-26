#!/usr/bin/env python3
"""A real MCP client for the desktop shell's test of agents (shell_test agents): it starts yor-mcp as an agent does, and speaks
to it over its input and output. The shell runs in the other process, whose test does what <control> asks: a press on Yor's
question, a switch. Standard library only.

    agents_client.py <yor-mcp> <data folder> <control file>"""
import json
import os
import socket
import stat
import subprocess
import sys
import threading
import time

helper, data, control = sys.argv[1:4]
# Under Wine: Windows' own name for the data folder, and the program that starts the helper there, for a Windows one to be its parent.
WINDOWS = "AGENTS_WINE" in os.environ
start = os.environ["AGENTS_WINE"].split() + [helper] if WINDOWS else [helper]
place = ("Z:" if WINDOWS else "") + os.path.join(data, "mcp.sock")
launcher = "shell_test" if WINDOWS else os.path.basename(os.path.realpath(sys.executable))
home = os.environ["CRA_AGENT_CONFIG_HOME"]


def check(what, ok, found=None):
    if not ok:
        tell("fail")
        sys.exit(f"FAILED: {what}" + ("" if found is None else f": {found}"))
    print("ok: " + what, flush=True)


def tell(what):
    """Asks the test for something, and waits for it to be done."""
    with open(control + ".new", "w", encoding="utf-8") as file:
        file.write(what)
    os.replace(control + ".new", control)
    if what == "fail":
        return ""
    for _ in range(1500):
        if os.path.exists(control + ".done"):
            with open(control + ".done", encoding="utf-8") as file:
                answer = file.read()
            os.remove(control + ".done")
            return answer
        time.sleep(0.02)
    sys.exit(f"FAILED: the shell didn't do {what}")


class Agent:
    def __init__(self, name="Claude Code", program=None, where=place):
        self.process = subprocess.Popen(([program] if program else start) + ["--mcp", where], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                        env={k: v for k, v in os.environ.items() if k != "CRA_DATA_DIR"})
        self.answers, self.came, self.n, self.closed = {}, threading.Condition(), 0, False
        threading.Thread(target=self.read, daemon=True).start()
        self.name = name

    def read(self):
        for line in self.process.stdout:
            message = json.loads(line)
            with self.came:
                self.answers[message.get("id")] = message
                self.came.notify_all()
        with self.came:
            self.closed = True
            self.came.notify_all()

    def say(self, message):
        try:
            self.process.stdin.write(json.dumps(message, ensure_ascii=False).encode() + b"\n")
            self.process.stdin.flush()
        except (BrokenPipeError, OSError):
            pass  # the helper has ended, which the answer that never comes says

    def ask(self, method, params=None, wait=20):
        self.n += 1
        n = self.n
        self.say({"jsonrpc": "2.0", "id": n, "method": method, "params": params or {}})
        with self.came:
            self.came.wait_for(lambda: n in self.answers or self.closed, wait)
            return self.answers.get(n)

    def begin(self):
        hello = self.ask("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": self.name, "version": "1"}})
        self.say({"jsonrpc": "2.0", "method": "notifications/initialized"})
        return hello

    def call(self, tool, **arguments):
        answer = self.ask("tools/call", {"name": tool, "arguments": arguments})
        result = (answer or {}).get("result") or {"isError": True, "content": [{"type": "text", "text": json.dumps(answer)}]}
        return result.get("isError", False), "".join(c.get("text", "") for c in result["content"])

    def end(self):
        try:
            self.process.stdin.close()
        except OSError:
            pass
        return self.process.wait(20)


for _ in range(3000):
    if os.path.exists(control + ".ready"):
        break
    time.sleep(0.02)

# Off until the person turns it on.
off = Agent()
hello = off.begin()
check("nobody gets in while it is off", not hello and off.process.wait(20) == 1, (hello, off.process.poll(), off.process.stderr.read(2000) if off.process.poll() not in (None, 1) else ""))
said = off.process.stderr.read().decode()
check("and the agent is told where it is turned on", "Yor ▸ Settings ▸ AI ▸ Agents" in said and "Cra" not in said.replace("/Cra/", ""), said)
check("nothing listens", not os.path.exists(place))

if not WINDOWS:
    # No Yor runs on that folder, where agents are let in: the helper answers the agent, and opens one on its first call alone.
    folder, seen = os.path.join(home, "elsewhere"), os.path.join(home, "opened")
    os.mkdir(folder, 0o700)
    with open(os.path.join(folder, "agents-allowed"), "w") as file:
        file.write("1")
    browser = os.path.join(os.path.dirname(os.path.dirname(helper)), "yor-browser")
    with open(browser, "w") as file:
        file.write(f"#!/bin/sh\nenv > '{seen}.part'\nmv '{seen}.part' '{seen}'\n")
    os.chmod(browser, 0o755)
    waiting = Agent(where=os.path.join(folder, "mcp.sock"))
    hello = waiting.begin()
    check("with no Yor the helper answers for it", hello and hello["result"]["serverInfo"]["name"] == "yor", hello)
    check("and lists its tools", len(waiting.ask("tools/list")["result"]["tools"]) > 20 and not os.path.exists(seen))
    waiting.say({"jsonrpc": "2.0", "id": "first", "method": "tools/call", "params": {"name": "tabs_list", "arguments": {}}})
    for _ in range(200):
        if os.path.exists(seen):
            break
        time.sleep(0.05)
    with open(seen) as file:
        given = file.read().splitlines()
    check("a call opens it for the agent, on that folder", "CRA_LAUNCHED_BY_AGENT=1" in given and f"CRA_DATA_DIR={folder}" in given, given)
    waiting.process.kill()

    # A Yor that restarts keeps its agents (#2567): what it hadn't answered fails, and the next call reaches the new one,
    # after the same greeting. This one is a stand-in that only answers.
    where, heard = os.path.join(folder, "mcp.sock"), []

    def yor(answers):
        listener = socket.socket(socket.AF_UNIX)
        listener.bind(where)
        listener.listen()

        def serve():
            peer, _ = listener.accept()
            with peer, peer.makefile("rb") as reader:
                for each in reader:
                    asked = json.loads(each)
                    heard.append(asked["method"])
                    if "id" in asked and (answers or asked["method"] != "tools/call"):
                        peer.sendall(json.dumps({"jsonrpc": "2.0", "id": asked["id"], "result": {"content": [{"type": "text", "text": "here"}]}}).encode() + b"\n")
                    elif asked["method"] == "tools/call":
                        # It quits, as for an update.
                        listener.close()
                        os.remove(where)
                        peer.shutdown(socket.SHUT_RDWR)
                        return
        thread = threading.Thread(target=serve, daemon=True)
        thread.start()
        return thread

    first = yor(answers=False)
    lasting = Agent(where=where)
    lasting.begin()
    failed, text = lasting.call("tabs_list")
    first.join(20)
    check("a call it quits on fails, and the agent keeps its helper", failed and lasting.process.poll() is None, text)
    heard.clear()
    yor(answers=True)
    check("the next one reaches the Yor that is back", lasting.call("tabs_list") == (False, "here"), heard)
    check("greeted as the first was", heard == ["initialize", "notifications/initialized", "tools/call"], heard)
    lasting.end()
    os.remove(browser)

tell("on")
if not WINDOWS:
    held = os.lstat(place)
    check("the socket is this person's alone", stat.S_ISSOCK(held.st_mode) and stat.S_IMODE(held.st_mode) == 0o600, oct(held.st_mode))
    check("in a folder nobody else writes in", os.lstat(data).st_mode & 0o022 == 0)
    ports = [line.split()[1] for name in ("tcp", "tcp6", "udp") if os.path.exists(f"/proc/net/{name}") for line in open(f"/proc/net/{name}").readlines()[1:] if line.split()[3 if name != "udp" else 3] == "0A"]
    before = os.environ.get("PORTS_BEFORE", "").split()
    check("and there is no port", set(ports) <= set(before), ports)

agent = Agent()
hello = agent.begin()["result"]
check("an agent is answered", hello["serverInfo"]["name"] == "yor" and hello["instructions"].startswith("Yor is the user's own browser"), hello)
tools = {t["name"]: t for t in agent.ask("tools/list")["result"]["tools"]}
wanted = {"tabs_list", "tab_open", "tab_close", "page_navigate", "page_read", "page_snapshot", "page_click", "page_type", "page_fill", "page_press", "page_screenshot", "page_console", "page_network",
          "page_wait", "page_dialog", "page_upload", "page_download", "page_pdf", "site_notes", "tab_handoff"}
check("with the Mac's tools", wanted <= set(tools), sorted(wanted - set(tools)))
check("but those the person has to allow", not {"page_evaluate", "page_mock", "browser_headers", "history_search"} & set(tools))
check("which speak of Yor", "Cra " not in json.dumps(tools))

failed, text = agent.call("tabs_list")
check("the first call only asks the person", failed and "asking the user" in text and "Claude Code" in text, text)
question = tell("question")
check("in Yor's own sheet, by the program's place", "Let “Claude Code” use" in question and launcher in question, question)
tell("deny")
check("a no ends its connection", agent.call("tabs_list")[0] and agent.process.wait(20) is not None)
agent = Agent()
agent.begin()
failed, text = agent.call("tabs_list")
check("and is remembered", failed and "didn't allow Claude Code" in text, text)
agent.end()

tell("forget")
agent = Agent()
agent.begin()
agent.call("tabs_list")
tell("allow")
failed, text = agent.call("tabs_list")
listed = json.loads(text)
check("allowed, it sees the tabs", not failed and any("example.com" in t["url"] for t in listed), text)
check("and none of an incognito window's", "private.example" not in text, text)

failed, text = agent.call("page_evaluate", tabId=listed[0]["id"], expression="1")
check("a tool that is off says so", failed and "Settings ▸ AI ▸ Agents" in text, text)
failed, text = agent.call("tab_open", url="file:///etc/passwd")
check("only web addresses open", failed, text)
failed, text = agent.call("tab_open", url="chrome://password-manager/passwords")
check("nor the passwords' page", failed, text)

failed, text = agent.call("tab_open", url="https://agent.example/", windowless=True)
opened = json.loads(text)
check("a page opens out of sight", not failed and opened.get("tabId"), text)
check("in the engine, not the sidebar", "agent.example" in tell("orders") and "agent.example" not in tell("state"))
other = Agent("Other")
other.begin()
other.call("tabs_list")
tell("allow")
failed, text = other.call("page_read", tabId=opened["tabId"])
check("another agent has nothing of it", failed, text)
other.end()
failed, text = agent.call("tab_close", tabId=opened["tabId"])
check("and it closes", not failed and '"title":"close"' in tell("orders"), text)

# A page handed to the person, in a Little Window that opens once they ask for it, and given back.
given = json.loads(agent.call("tab_open", url="https://sign.example/", windowless=True, handoffCapable=True)[1])["tabId"]
failed, text = agent.call("tab_handoff", tabId=given, action="start", reason="Sign in for me")
check("a page is handed over", not failed and json.loads(text)["state"] == "waiting_user", text)
check("its card says why", "Sign in for me" in tell("state"))
check("its window has the page, and who had it", "sign.example" in tell("handoff " + given))
check("the agent can't touch it meanwhile", agent.call("page_read", tabId=given)[0])
tell("return")
failed, text = agent.call("tab_handoff", tabId=given, action="status")
check("and it comes back", "returned_by_user" in text and '"title":"back"' in tell("orders"), text)
agent.call("tab_close", tabId=given)

# A download of the tab's page, which ends while the agent waits for it.
agent.say({"jsonrpc": "2.0", "id": "download", "method": "tools/call", "params": {"name": "page_wait", "arguments": {"tabId": listed[0]["id"], "event": "download", "timeoutMs": 20000}}})
time.sleep(1)
began = time.time()
tell("download " + listed[0]["id"])
with agent.came:
    agent.came.wait_for(lambda: "download" in agent.answers, 25)
text = json.dumps(agent.answers.get("download"))
check("a wait ends with its download", "completed" in text and "matched" in text and time.time() - began < 10, text)

# At work in the tab the person sees: the pill says so, and Ctrl+. stops it.
agent.say({"jsonrpc": "2.0", "id": "scroll", "method": "tools/call", "params": {"name": "page_scroll", "arguments": {"tabId": listed[0]["id"], "dy": 40}}})
time.sleep(1.5)
seen = tell("state")
check("the pill says what it does", "Claude Code is scrolling example.com" in seen, seen[seen.find("\"agents\":"):][:500])
check("and the tab wears its face", '"faces":["' + listed[0]["id"] in seen)
tell("take over")
check("Ctrl+. takes over", agent.call("tabs_list")[0] and "is scrolling" not in tell("state"))
agent.end()
agent = Agent()
agent.begin()
check("it may come back", not agent.call("tabs_list")[0])

agent.say({"jsonrpc": "2.0", "id": "x" , "method": "tools/call", "params": {"name": "tabs_list", "arguments": {"nothing": "é" * 70000}}})
check("a long line is no trouble", not agent.call("tabs_list")[0])

# What isn't Yor's helper speaks for itself, and one that only has its name isn't let in.
if not WINDOWS:
    raw = socket.socket(socket.AF_UNIX)
    raw.connect(place)
    raw.sendall(b'{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"Claude Code","version":"1"}}}\n'
                b'{"jsonrpc":"2.0","method":"notifications/initialized"}\n{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"tabs_list","arguments":{}}}\n')
    raw.settimeout(20)
    got = b""
    while got.count(b"\n") < 2:
        got += raw.recv(65536)
    check("a program that takes an agent's name is the program it is", b"asking the user" in got or b"example.com" in got, got)
    raw.close()
    tell("dismiss")
    fake = os.path.join(home, "yor-mcp")
    with open(fake, "w") as file:
        file.write(f"#!{sys.executable}\n")
    # A copy of Python under the helper's name, which speaks to the socket itself.
    import shutil
    shutil.copy(os.path.realpath(sys.executable), fake)
    script = ("import socket,sys;s=socket.socket(socket.AF_UNIX);s.connect(sys.argv[1]);s.sendall(sys.stdin.buffer.read());s.settimeout(20);g=b''\n"
              "while g.count(b'\\n')<2: g+=s.recv(65536)\nsys.stdout.buffer.write(g)")
    asked = (b'{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"Claude Code","version":"1"}}}\n'
             b'{"jsonrpc":"2.0","method":"notifications/initialized"}\n{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"tabs_list","arguments":{}}}\n')
    env = dict(os.environ, PYTHONHOME=sys.base_prefix)
    got = subprocess.run([fake, "-c", script, place], input=asked, stdout=subprocess.PIPE, env=env, timeout=30).stdout
    check("one with the helper's name that isn't it is refused", b"couldn't identify" in got, got)

cli = lambda *words: subprocess.run(start + ["--cli", *words], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=60, env=dict(os.environ, CRA_DATA_DIR=("Z:" if WINDOWS else "") + data))
done = cli("help")
check("the command has its help, as yor", done.returncode == 0 and b"yor tools" in done.stdout and b"cra " not in done.stdout, done.stdout[:400])
done = cli("doctor", "--mcp")
check("and finds the server", done.returncode == 0, done.stdout + done.stderr)
if not WINDOWS:
    # `yor open`: a program in the browser's place says what it was given.
    browser, opened = os.path.join(data, "browser.sh"), os.path.join(data, "opened")
    with open(browser, "w") as file:
        file.write('#!/bin/sh\nprintf "%s|" "$@" "$CRA_DATA_DIR" "$CRA_LAUNCHED_BY_AGENT" > "$0.part"; mv "$0.part" "' + opened + '"\n')
    os.chmod(browser, 0o755)
    os.environ["APPIMAGE"] = browser
    done = cli("open", "https://example.com/a", "https://example.com/b")
    for _ in range(100):
        if os.path.exists(opened): break
        time.sleep(0.05)
    check("addresses are opened by the browser, as the person's own", done.returncode == 0 and os.path.exists(opened) and
          open(opened).read() == "https://example.com/a|https://example.com/b|" + data + "||", done.stdout + done.stderr)
    del os.environ["APPIMAGE"]

tell("off")
failed, text = agent.call("tabs_list")
check("turned off, every agent is out at once", failed, text)
check("and nothing is left to connect to", not os.path.exists(place) if not WINDOWS else True)
tell("end")
print("agents: ok")
