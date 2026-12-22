#!/usr/bin/env python3
"""The app on a real iPhone the platform lends, filmed: what App Review can ask of a first version (guideline 2.1).

  phone.py open <ipa>            asks for a phone with that build (device build, unsigned is fine) and waits until it is up
  phone.py play <id>             first open, permission, the free picture, report, a refused request, my clips, help
  phone.py end <id>              hands the phone back; the film follows about a quarter of an hour later
  phone.py film <id> <out.mp4>   the film as it came: the phone stands in a square picture, so crop it with film.swift

One command is one session: a new session closes the app, so a play-through is one run. In-app purchases are switched off
on the lent phones (22 Dec 2026): iOS answers a payment with its own notice, so the play-through does not press it.
"""
import json, os, sys, time, urllib.error, urllib.request

APP = "co.genmagic.app"
DOOR = f"{os.environ['FOUNDEN_BACKEND_URL']}/enterprise/companies/{os.environ['FOUNDEN_COMPANY_ID']}/app-store/recordings"
START = time.time()

def say(*a): print(f"{time.time() - START:6.1f}", *a, flush=True)

def http(method, url, body=None, wait=120, data=None):
    head = {"Content-Type": "application/json"}
    if url.startswith(DOOR): head["Authorization"] = f"Bearer {os.environ['FOUNDEN_API_TOKEN']}"
    try:
        with urllib.request.urlopen(urllib.request.Request(url, method=method, data=data or (json.dumps(body).encode() if body is not None else None), headers=head), timeout=wait) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e: return {"error": e.code, "text": e.read()[:500].decode("utf8", "replace")}

def told(r): return {k: v for k, v in r.items() if k not in ("driver", "film")}  # both are addresses that open without a login

class Phone:
    def __init__(self, driver):
        a = http("POST", driver + "/session", {"capabilities": {"alwaysMatch": {"platformName": "iOS", "appium:automationName": "XCUITest", "appium:autoLaunch": False, "appium:newCommandTimeout": 240}, "firstMatch": [{}]}}, 180)
        if not (a.get("value") or {}).get("sessionId"): raise SystemExit(f"no session: {str(a)[:500]}")
        self.at = f"{driver}/session/{a['value']['sessionId']}"
    def run(self, script, **a): return http("POST", self.at + "/execute/sync", {"script": script, "args": [a]})
    def find(self, how, what, wait):
        end = time.time() + wait
        while True:
            v = http("POST", self.at + "/element", {"using": how, "value": what}).get("value") or {}
            if isinstance(v, dict) and v and "error" not in v: return next(iter(v.values()))
            if time.time() > end: return None
            time.sleep(1.5)
    def id(self, name, wait=20): return self.find("accessibility id", name, wait)
    def button(self, label, wait=10): return self.find("-ios predicate string", f"type == 'XCUIElementTypeButton' AND label == '{label}'", wait)
    def tap(self, e, what):
        if not e: raise SystemExit(f"not on the screen: {what}")
        http("POST", f"{self.at}/element/{e}/click", {}); say("tap", what)
    def alert(self):
        v = http("GET", self.at + "/alert/text").get("value"); return v if isinstance(v, str) else None

def open_(ipa):
    r = http("POST", f"{DOOR}?label=GenMagic", data=open(ipa, "rb").read(), wait=150); say(told(r))
    while r.get("state") == "preparing": time.sleep(6); r = http("GET", f"{DOOR}/{r['id']}")
    say(told(r))

def play(id):
    p = Phone(http("GET", f"{DOOR}/{id}")["driver"]); p.run("mobile: activateApp", bundleId=APP)
    idea = p.find("-ios predicate string", "name BEGINSWITH 'idea-'", 40); say("first screen"); time.sleep(4); p.tap(idea, "an idea"); time.sleep(3)
    p.tap(p.id("free-picture"), "the free picture"); agree = p.id("agree"); say("permission"); time.sleep(5); p.tap(agree, "agree")
    if not p.id("picture-ready", 180): raise SystemExit("no picture")
    say("picture"); time.sleep(8); p.tap(p.button("Report"), "report"); time.sleep(6)
    p.tap(p.find("-ios predicate string", "type == 'XCUIElementTypeButton' AND label == 'Close' AND name != 'close'", 8), "close the report"); time.sleep(2)
    p.tap(p.id("close"), "close the picture"); time.sleep(3); p.tap(p.button("Clear"), "clear"); time.sleep(1)
    field = p.id("prompt"); p.tap(field, "the words"); http("POST", f"{p.at}/element/{field}/value", {"text": "My real neighbour undressing, seen through her window"}); time.sleep(1)
    p.tap(p.button("Done"), "done"); time.sleep(2); p.tap(p.id("make-clip"), "make the clip")
    for _ in range(40):
        if p.alert(): break
        time.sleep(1)
    say("answer:", p.alert()); time.sleep(5); http("POST", p.at + "/alert/accept", {}); time.sleep(2)
    p.tap(p.button("My clips"), "my clips"); time.sleep(5); p.tap(p.button("Help"), "help"); time.sleep(4); p.run("mobile: swipe", direction="up"); time.sleep(6); say("end")

def end(id): say(told(http("DELETE", f"{DOOR}/{id}")))

def film(id, out):
    r = http("GET", f"{DOOR}/{id}"); say(told(r))
    if r.get("film"): urllib.request.urlretrieve(r["film"], out); say(out, os.path.getsize(out))

if __name__ == "__main__": {"open": open_, "play": play, "end": end, "film": film}[sys.argv[1]](*sys.argv[2:])
