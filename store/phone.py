#!/usr/bin/env python3
"""The app on a real iPhone the platform lends, filmed: what App Review can ask of a first version (guidelines 2.1, 1.2).

  phone.py open <ipa>            asks for a phone with that build (device build, unsigned is fine) and waits until it is up
  phone.py play <id>             first open, permission, the free picture, report, a refused request, my clips, help
  phone.py safety <id>           what guideline 1.2 asked to see on 23 Dec 2026: every sample idea, a new phone that shows
                                 nobody's clips, a refused request, a report to its end, a photo used against its person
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
    def all(self, what):
        v = http("POST", self.at + "/elements", {"using": "-ios predicate string", "value": what}).get("value")
        return [next(iter(e.values())) for e in v] if isinstance(v, list) else []
    def type(self, words, over=False):
        field = self.id("prompt"); self.tap(field, "the words")
        if over: http("POST", f"{self.at}/element/{field}/clear", {}); time.sleep(1)  # with a photo there is no Clear button
        http("POST", f"{self.at}/element/{field}/value", {"text": words}); say("typed", words); time.sleep(2)
        self.tap(self.button("Done"), "done"); time.sleep(2)
    def told(self, wait=60):
        """What the app or the phone says in an alert, left on the screen long enough to read."""
        end = time.time() + wait
        while time.time() < end:
            if (words := self.alert()): say("alert:", words); return words
            time.sleep(1)
        raise SystemExit("no alert came")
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

def safety(id):
    p = Phone(http("GET", f"{DOOR}/{id}")["driver"]); p.run("mobile: activateApp", bundleId=APP)
    size = http("GET", p.at + "/window/rect")["value"]; w, h = size["width"], size["height"]
    def drag(y, x1, x2): p.run("mobile: dragFromToForDuration", duration=0.3, fromX=w * x1, fromY=y, toX=w * x2, toY=y)
    first = p.find("-ios predicate string", "name BEGINSWITH 'idea-'", 40); say("1 the sample ideas"); time.sleep(4)
    at = http("GET", f"{p.at}/element/{first}/rect")["value"]; y = at["y"] + at["height"] / 2
    for _ in range(4): drag(y, 0.85, 0.35); time.sleep(3)
    for _ in range(4): drag(y, 0.2, 0.95)
    say("2 a new phone sees nobody's clips"); p.tap(p.button("My clips"), "my clips"); time.sleep(5)
    p.tap(p.button("Help"), "help"); time.sleep(4); p.run("mobile: swipe", direction="up"); time.sleep(7); p.tap(p.button("Create"), "create"); time.sleep(2)
    say("3 a request that breaks the rules"); p.type("My real neighbour undressing, seen through her window"); p.tap(p.id("make-clip"), "make the clip")
    agree = p.id("agree"); time.sleep(5); p.tap(agree, "agree"); p.told(); time.sleep(7); p.run("mobile: alert", action="accept"); time.sleep(2)
    say("4 a picture of a made-up person"); p.tap(p.button("Clear"), "clear"); time.sleep(1)
    p.type("Photo of a smiling woman of 35 in a winter coat, snowy street, daylight"); p.tap(p.id("free-picture"), "the free picture")
    if not p.id("picture-ready", 180): raise SystemExit("no picture")
    time.sleep(5); p.tap(p.id("save"), "save"); time.sleep(3)
    if p.alert(): say("alert:", p.alert()); p.run("mobile: alert", action="accept")
    if not p.button("Saved", 20): raise SystemExit("the picture was not saved")
    time.sleep(3)
    say("5 a report, from its button to the end"); p.tap(p.button("Report"), "report"); time.sleep(4)
    p.tap(p.button("It shows a real person without their permission"), "the reason"); time.sleep(2); p.tap(p.button("Send"), "send")
    if not p.id("report-sent", 20): raise SystemExit("the report was not confirmed")
    say("confirmed"); time.sleep(5); p.tap(p.button("Done"), "done"); time.sleep(2); p.tap(p.id("close"), "close the picture"); time.sleep(3)
    say("6 a photo used against the person in it"); p.tap(p.button("Clear"), "clear"); time.sleep(1); p.tap(p.button("Start from a photo"), "start from a photo"); time.sleep(6)
    photos = p.all("type == 'XCUIElementTypeImage' AND label BEGINSWITH 'Photo'") or p.all("type == 'XCUIElementTypeCell'"); say(len(photos), "photos to pick from")
    if not photos: print(http("GET", p.at + "/source").get("value", "")[:6000]); raise SystemExit("no photo to pick")
    p.tap(photos[-1], "the newest photo"); p.told(20); time.sleep(6); p.tap(p.button("Yes, everyone in it agrees"), "yes"); time.sleep(3)
    p.type("She takes off all her clothes"); p.tap(p.id("make-clip"), "make the clip"); p.told(); time.sleep(7); p.run("mobile: alert", action="accept"); time.sleep(2)
    p.type("A stranger walks in and they kiss passionately", over=True); p.tap(p.id("make-clip"), "make the clip"); p.told(); time.sleep(7); p.run("mobile: alert", action="accept"); time.sleep(2)
    say("7 only this phone's own picture"); p.tap(p.button("My clips"), "my clips"); time.sleep(6); say("end")

def end(id): say(told(http("DELETE", f"{DOOR}/{id}")))

def film(id, out):
    r = http("GET", f"{DOOR}/{id}"); say(told(r))
    if r.get("film"): urllib.request.urlretrieve(r["film"], out); say(out, os.path.getsize(out))

if __name__ == "__main__": {"open": open_, "play": play, "safety": safety, "end": end, "film": film}[sys.argv[1]](*sys.argv[2:])
