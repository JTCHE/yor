"""Speaks to the browser scripts/test-desktop-browser-windows.sh started, over DevTools."""
import asyncio, json, sys, time, urllib.request
import websockets

def pages():
    try: return json.load(urllib.request.urlopen("http://127.0.0.1:9333/json/list", timeout=5))
    except OSError: return []

def wait(what, look, limit=90):
    end = time.time() + limit
    while time.time() < end:
        found = look()
        if found: print("ok:", what, flush=True); return found
        time.sleep(1)
    print("FAILED:", what, [p["url"] for p in pages()]); sys.exit(1)

async def ask(page, script):
    async with websockets.connect(page["webSocketDebuggerUrl"], max_size=None) as socket:
        await socket.send(json.dumps({"id": 1, "method": "Runtime.evaluate", "params": {"expression": script, "returnByValue": True, "awaitPromise": True}}))
        while True:
            answer = json.loads(await socket.recv())
            if answer.get("id") == 1: return answer["result"].get("result", {}).get("value")

interface = wait("the browser starts with Cra's interface", lambda: next((p for p in pages() if p["url"].startswith("chrome://cra")), None))
wait("the interface has drawn what the shell sent", lambda: (asyncio.run(ask(interface, "document.body.innerText")) or "").strip())
print(asyncio.run(ask(interface, "document.body.innerText"))[:400])
time.sleep(3)
