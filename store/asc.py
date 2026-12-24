#!/usr/bin/env python3
"""GenMagic for iPhone in App Store Connect, through the Founden platform's API door. Every step can be run again.

  asc.py listing              words (listing.json), category, age answers, rights, free app, where it is offered, notices address
  asc.py pictures <dir>       the framed PNGs of <dir>, sorted, in the 6.9" slot
  asc.py iap-picture <clips png> <pack png>   what App Review sees beside each in-app purchase
  asc.py review [phone]       notes for App Review, with the contact when a phone is given
  asc.py attach <file>...     what App Review gets beside the notes, in place of what was there: the film of the app on a real
                              iPhone (phone.py) and the safety document (safety-document.mts)
  asc.py build <number>       that processed build on version 1.0
  asc.py submit               version 1.0 and the in-app purchases to App Review
  asc.py state                what Apple holds now
The in-app purchases themselves: iap.py.
"""
import hashlib, os, json, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
from iap import APP, CLOSED, HERE, call, rel

META = json.load(open(os.path.join(HERE, "listing.json")))
NOTICES = "https://genmagic.co/api/ios/notices"
# What a made clip can show within the content rules (docs: mild fights in a cartoon, a spooky scene); nothing sexual.
MILD = {"violenceCartoonOrFantasy", "horrorOrFearThemes", "violenceRealistic", "gunsOrOtherWeapons"}
NONE = {"alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "matureOrSuggestiveThemes", "medicalOrTreatmentInformation",
        "profanityOrCrudeHumor", "sexualContentGraphicAndNudity", "sexualContentOrNudity", "violenceRealisticProlongedGraphicOrSadistic"}
NO = {"advertising", "ageAssurance", "datingAndRelationships", "gambling", "healthOrWellnessTopics", "lootBox", "messagingAndChat", "parentalControls",
      "sharedLocation", "socialMedia", "socialMediaAgeRestricted", "unrestrictedWebAccess", "userGeneratedContent"}


def patch(kind, id, attributes=None, relationships=None):
    d = {"type": kind, "id": id}
    if attributes: d["attributes"] = attributes
    if relationships: d["relationships"] = relationships
    return call("PATCH", f"v1/{kind}/{id}", {"data": d})

def version(): return call("GET", f"v1/apps/{APP}/appStoreVersions?filter[platform]=IOS")["data"][0]["id"]
def info(): return call("GET", f"v1/apps/{APP}/appInfos")["data"][0]["id"]
def english(path): return next(l["id"] for l in call("GET", path)["data"] if l["attributes"]["locale"] == "en-US")
def places():
    return [t["id"] for t in call("GET", "v1/territories?limit=200")["data"] if t["id"] not in CLOSED]

def words():
    v, i = version(), info()
    patch("apps", APP, {"contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT", "subscriptionStatusUrl": NOTICES, "subscriptionStatusUrlVersion": "V2",
                        "subscriptionStatusUrlForSandbox": NOTICES, "subscriptionStatusUrlVersionForSandbox": "V2"})
    patch("appInfos", i, relationships={"primaryCategory": rel("appCategories", "PHOTO_AND_VIDEO"), "secondaryCategory": rel("appCategories", "ENTERTAINMENT")})
    patch("appInfoLocalizations", english(f"v1/appInfos/{i}/appInfoLocalizations"), {k: META[k] for k in ("name", "subtitle", "privacyPolicyUrl")})
    patch("appStoreVersions", v, {"copyright": META["copyright"]})
    patch("appStoreVersionLocalizations", english(f"v1/appStoreVersions/{v}/appStoreVersionLocalizations"),
          {k: META[k] for k in ("description", "keywords", "promotionalText", "supportUrl", "marketingUrl")})
    return "words set"

def age():
    a = call("GET", f"v1/appInfos/{info()}/ageRatingDeclaration")["data"]
    answers = {k: ("INFREQUENT_OR_MILD" if k in MILD else "NONE" if k in NONE else False) for k in a["attributes"] if k in MILD | NONE | NO}
    left = [k for k in a["attributes"] if k not in MILD | NONE | NO]
    patch("ageRatingDeclarations", a["id"], answers)
    return f"age answers set, left as they were: {left}"

def free():
    pts = call("GET", f"v1/apps/{APP}/appPricePoints?filter[territory]=USA&limit=200")["data"]
    p = next(x for x in pts if float(x["attributes"]["customerPrice"]) == 0)
    call("POST", "v1/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {"app": rel("apps", APP), "baseTerritory": rel("territories", "USA"),
        "manualPrices": {"data": [{"type": "appPrices", "id": "${free}"}]}}},
        "included": [{"type": "appPrices", "id": "${free}", "attributes": {"startDate": None}, "relationships": {"appPricePoint": rel("appPricePoints", p["id"])}}]})
    return "free to download"

def offered():
    if call("GET", f"v1/apps/{APP}/appAvailabilityV2", ok=(404,)).get("data"): return "already offered"
    where = places()
    every = where + sorted(CLOSED)
    call("POST", "v2/appAvailabilities", {"data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": False}, "relationships": {
        "app": rel("apps", APP), "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": f"${{{t}}}"} for t in every]}}},
        "included": [{"type": "territoryAvailabilities", "id": f"${{{t}}}", "attributes": {"available": t not in CLOSED}, "relationships": {"territory": rel("territories", t)}} for t in every]})
    return f"offered in {len(where)} places"

def listing():
    with ThreadPoolExecutor(4) as pool:
        for job in [pool.submit(f) for f in (words, age, free, offered)]:
            try: print(job.result(), flush=True)
            except Exception as e: print("FAILED", e, flush=True)

def upload(kind, body, data):
    made = call("POST", f"v1/{kind}", {"data": {"type": kind, **body}})["data"]
    for op in made["attributes"]["uploadOperations"]:
        urllib.request.urlopen(urllib.request.Request(op["url"], data=data[op["offset"]:op["offset"] + op["length"]], method=op["method"],
                               headers={h["name"]: h["value"] for h in op.get("requestHeaders", [])}), timeout=120).read()
    patch(kind, made["id"], {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()})
    return made["id"]

def pictures(folder):
    loc = english(f"v1/appStoreVersions/{version()}/appStoreVersionLocalizations")
    sets = call("GET", f"v1/appStoreVersionLocalizations/{loc}/appScreenshotSets")["data"]
    s = next((x["id"] for x in sets if x["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None) or call("POST", "v1/appScreenshotSets", {"data": {
        "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"}, "relationships": {"appStoreVersionLocalization": rel("appStoreVersionLocalizations", loc)}}})["data"]["id"]
    for old in call("GET", f"v1/appScreenshotSets/{s}/appScreenshots")["data"]: call("DELETE", f"v1/appScreenshots/{old['id']}")
    ids = []
    for name in sorted(f for f in os.listdir(folder) if f.endswith(".png")):
        data = open(os.path.join(folder, name), "rb").read()
        ids.append(upload("appScreenshots", {"attributes": {"fileName": name, "fileSize": len(data)}, "relationships": {"appScreenshotSet": rel("appScreenshotSets", s)}}, data))
        print("picture", name, flush=True)
    call("PATCH", f"v1/appScreenshotSets/{s}/relationships/appScreenshots", {"data": [{"type": "appScreenshots", "id": i} for i in ids]})

def purchases(): return call("GET", f"v1/apps/{APP}/inAppPurchasesV2?limit=50")["data"]

def iap_picture(clips, pack):
    def one(p):
        path = pack if "pictures" in p["attributes"]["productId"] else clips
        data = open(path, "rb").read()
        old = call("GET", f"v2/inAppPurchases/{p['id']}/appStoreReviewScreenshot", ok=(404,)).get("data")
        if old: call("DELETE", f"v1/inAppPurchaseAppStoreReviewScreenshots/{old['id']}")
        upload("inAppPurchaseAppStoreReviewScreenshots", {"attributes": {"fileName": os.path.basename(path), "fileSize": len(data)}, "relationships": {"inAppPurchaseV2": rel("inAppPurchases", p["id"])}}, data)
        return p["attributes"]["productId"]
    for p in purchases(): print("picture on", one(p), flush=True)

def review(phone=None):
    v = version()
    if not phone:
        patch("appStoreReviewDetails", call("GET", f"v1/appStoreVersions/{v}/appStoreReviewDetail")["data"]["id"], {"notes": META["reviewNotes"]})
        return print("review notes set, contact as it was")
    a = {"contactFirstName": "Yuma", "contactLastName": "Heymans", "contactPhone": phone, "contactEmail": "hello@genmagic.co", "demoAccountRequired": False, "notes": META["reviewNotes"]}
    cur = call("GET", f"v1/appStoreVersions/{v}/appStoreReviewDetail", ok=(404,)).get("data")
    if cur: patch("appStoreReviewDetails", cur["id"], a)
    else: call("POST", "v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": a, "relationships": {"appStoreVersion": rel("appStoreVersions", v)}}})
    print("review details set")

def attach(*paths):
    d = call("GET", f"v1/appStoreVersions/{version()}/appStoreReviewDetail")["data"]["id"]
    for old in call("GET", f"v1/appStoreReviewDetails/{d}/appStoreReviewAttachments")["data"]: call("DELETE", f"v1/appStoreReviewAttachments/{old['id']}")
    for path in paths:
        data = open(path, "rb").read()
        made = upload("appStoreReviewAttachments", {"attributes": {"fileName": os.path.basename(path), "fileSize": len(data)}, "relationships": {"appStoreReviewDetail": rel("appStoreReviewDetails", d)}}, data)
        for _ in range(12):
            at = call("GET", f"v1/appStoreReviewAttachments/{made}")["data"]["attributes"]
            if at["assetDeliveryState"]["state"] not in ("AWAITING_UPLOAD", "UPLOAD_COMPLETE"): break
            time.sleep(5)
        print("attached", at["fileName"], at["fileSize"], at["assetDeliveryState"], flush=True)

def build(number):
    b = call("GET", f"v1/builds?filter[app]={APP}&filter[version]={number}")["data"]
    if not b: raise SystemExit(f"build {number} is not in App Store Connect yet")
    print("build", number, b[0]["attributes"].get("processingState"))
    call("PATCH", f"v1/appStoreVersions/{version()}/relationships/build", {"data": {"type": "builds", "id": b[0]["id"]}})
    print("on version 1.0")

def submit():
    """The version and every in-app purchase in one submission: Apple wants an app's first purchases with a version."""
    held = call("GET", f"v1/reviewSubmissions?filter[app]={APP}&filter[platform]=IOS")["data"]
    back = next((r["id"] for r in held if r["attributes"]["state"] == "UNRESOLVED_ISSUES"), None)
    if back:  # sent back: the same submission goes in again, with what Apple refused marked as solved (23 Dec 2026)
        for i in call("GET", f"v1/reviewSubmissions/{back}/items?limit=50")["data"]:
            if i["attributes"]["state"] == "REJECTED": print("solved:", patch("reviewSubmissionItems", i["id"], {"resolved": True})["data"]["attributes"], flush=True)
        return hand_in(back)
    sub = next((r["id"] for r in held if r["attributes"]["state"] == "READY_FOR_REVIEW"), None) or call("POST", "v1/reviewSubmissions", {"data": {
        "type": "reviewSubmissions", "attributes": {"platform": "IOS"}, "relationships": {"app": rel("apps", APP)}}})["data"]["id"]
    def add(name, id):
        body = {"data": {"type": "reviewSubmissionItems", "relationships": {"reviewSubmission": rel("reviewSubmissions", sub), name: rel(name + "s", id)}}}
        try: call("POST", "v1/reviewSubmissionItems", body); print("in the submission:", name, flush=True)
        except RuntimeError as e:
            if "already" not in str(e).lower(): raise
            print("already in it:", name, flush=True)
    add("appStoreVersion", version())
    for p in purchases():
        if p["attributes"]["state"] == "APPROVED": continue
        add("inAppPurchaseVersion", call("GET", f"v2/inAppPurchases/{p['id']}/versions")["data"][0]["id"])
    hand_in(sub)

def hand_in(sub):
    for turn in range(4):
        try:
            print("submitted:", patch("reviewSubmissions", sub, {"submitted": True})["data"]["attributes"]["state"]); return
        except RuntimeError as e:
            if "try again later" not in str(e) or turn == 3: raise
            time.sleep(12)  # Apple is still preparing the version

def state():
    v = call("GET", f"v1/apps/{APP}/appStoreVersions?include=build")
    for x in v["data"]: print("version", x["attributes"]["versionString"], x["attributes"]["appVersionState"], "build", (x["relationships"].get("build", {}).get("data") or {}).get("id"))
    for p in purchases(): print("purchase", p["attributes"]["productId"], p["attributes"]["state"])
    for r in call("GET", f"v1/reviewSubmissions?filter[app]={APP}&filter[platform]=IOS")["data"]:
        items = call("GET", f"v1/reviewSubmissions/{r['id']}/items?limit=50")["data"]
        print("submission", r["id"], r["attributes"]["state"], r["attributes"].get("submittedDate"), [(i["attributes"]["state"], [k for k, w in i.get("relationships", {}).items() if w.get("data")]) for i in items])

if __name__ == "__main__":
    step, rest = sys.argv[1], sys.argv[2:]
    {"listing": listing, "pictures": pictures, "iap-picture": iap_picture, "review": review, "attach": attach, "build": build, "submit": submit, "state": state}[step](*rest)
