#!/usr/bin/env python3
"""The app's in-app purchases in App Store Connect, from products.json, through the Founden platform's API door.
Safe to run again: what exists is read first and only what is missing is made. Products run side by side."""
import json, os, time, urllib.request, urllib.error
from concurrent.futures import ThreadPoolExecutor
BASE = f"{os.environ['FOUNDEN_BACKEND_URL']}/enterprise/companies/{os.environ['FOUNDEN_COMPANY_ID']}/app-store/api/"
APP = "6850771430"
HERE = os.path.dirname(os.path.abspath(__file__))
# Not sold in: Indonesia, Nigeria, Argentina (GenMagic serves nobody there) and mainland China (generative AI needs a licence).
CLOSED = {"IDN", "NGA", "ARG", "CHN"}

def call(method, path, body=None, ok=()):
    req = urllib.request.Request(BASE + path, method=method, data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization": f"Bearer {os.environ['FOUNDEN_API_TOKEN']}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=50) as r:
            raw = r.read(); return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        text = e.read().decode()[:900]
        if e.code in ok: return {"error": e.code, "text": text}
        raise RuntimeError(f"{method} {path} -> {e.code}: {text}")

def rel(kind, id): return {"data": {"type": kind, "id": id}}

def territories():
    out, path = [], "v1/territories?limit=200"
    while path:
        page = call("GET", path); out += [t["id"] for t in page["data"]]
        nxt = page.get("links", {}).get("next"); path = nxt.split("apple.com/", 1)[1] if nxt else None
    return [t for t in out if t not in CLOSED]

def made(p):
    """One at a time: Apple answered 500 to three of four made at once (22 Dec 2026)."""
    for turn in range(4):
        try:
            return call("POST", "v2/inAppPurchases", {"data": {"type": "inAppPurchases", "attributes": {
                "name": p["ref"], "productId": p["id"], "inAppPurchaseType": "CONSUMABLE"}, "relationships": {"app": rel("apps", APP)}}})["data"]
        except RuntimeError as e:
            if "-> 500" not in str(e) or turn == 3: raise
            time.sleep(3)

def product(p, have, places):
    i = have[p["id"]]["id"]; log = [p["id"], i]
    if not call("GET", f"v2/inAppPurchases/{i}/inAppPurchaseLocalizations")["data"]:
        call("POST", "v1/inAppPurchaseLocalizations", {"data": {"type": "inAppPurchaseLocalizations", "attributes": {
            "locale": "en-US", "name": p["name"], "description": p["description"]}, "relationships": {"inAppPurchaseV2": rel("inAppPurchases", i)}}}); log.append("words")
    sched = call("GET", f"v2/inAppPurchases/{i}/iapPriceSchedule", ok=(404,))
    if sched.get("error") or not sched.get("data"):
        pts = call("GET", f"v2/inAppPurchases/{i}/pricePoints?filter[territory]=USA&limit=200")["data"]
        pt = next(x for x in pts if float(x["attributes"]["customerPrice"]) == float(p["usd"]))
        log.append(f"we get {pt['attributes'].get('proceeds')}")
        call("POST", "v1/inAppPurchasePriceSchedules", {"data": {"type": "inAppPurchasePriceSchedules", "relationships": {
            "inAppPurchase": rel("inAppPurchases", i), "baseTerritory": rel("territories", "USA"), "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${p}"}]}}},
            "included": [{"type": "inAppPurchasePrices", "id": "${p}", "attributes": {"startDate": None}, "relationships": {
                "inAppPurchaseV2": rel("inAppPurchases", i), "inAppPurchasePricePoint": rel("inAppPurchasePricePoints", pt["id"])}}]}); log.append("price")
    call("POST", "v1/inAppPurchaseAvailabilities", {"data": {"type": "inAppPurchaseAvailabilities", "attributes": {"availableInNewTerritories": False},
        "relationships": {"inAppPurchase": rel("inAppPurchases", i), "availableTerritories": {"data": [{"type": "territories", "id": t} for t in places]}}}}); log.append(f"{len(places)} places")
    log.append(call("GET", f"v2/inAppPurchases/{i}")["data"]["attributes"].get("state"))
    return log

if __name__ == "__main__":
    have = {x["attributes"]["productId"]: x for x in call("GET", f"v1/apps/{APP}/inAppPurchasesV2?limit=200")["data"]}
    places = territories(); todo = json.load(open(os.path.join(HERE, "products.json")))
    for p in todo:
        if p["id"] not in have: have[p["id"]] = made(p)
    with ThreadPoolExecutor(4) as ex:
        for f in [ex.submit(product, p, have, places) for p in todo]:
            try: print(*f.result())
            except Exception as e: print("FAILED", e)
