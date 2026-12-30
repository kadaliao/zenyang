#!/usr/bin/env python3
"""把 store/ 里的文案和截图填进 App Store Connect 的版本草稿，不提交审核：scripts/store.py

可以重复运行。审核联系人不进仓库，从同一账号下别的 App 抄（REVIEW_CONTACT_APP）。
"""
import hashlib, json, os, pathlib, subprocess, sys, time, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = "6850751794"
REVIEW_CONTACT_APP = os.environ.get("REVIEW_CONTACT_APP", "6840277208")
META = json.loads((ROOT / "store/metadata.json").read_text())


def asc(method, path, body=None):
    args = [str(ROOT / "scripts/asc.sh"), method, path]
    if body is not None:
        args.append(json.dumps(body, ensure_ascii=False))
    # 接口偶尔无故回 401，请求没有生效，重试是安全的。
    for _ in range(4):
        r = subprocess.run(args, capture_output=True, text=True)
        if '"NOT_AUTHORIZED"' not in r.stdout: break
        time.sleep(2)
    if r.returncode:
        sys.exit(f"{method} {path.split('?')[0]} 失败：{r.stdout}{r.stderr}")
    return json.loads(r.stdout) if r.stdout.strip() else {}


def patch(kind, id, attributes=None, relationships=None):
    data = {"type": kind, "id": id}
    if attributes: data["attributes"] = attributes
    if relationships: data["relationships"] = relationships
    asc("PATCH", f"/v1/{kind}/{id}", {"data": data})


def ref(kind, id): return {"data": {"type": kind, "id": id}}


version = next(v for v in asc("GET", f"/v1/apps/{APP}/appStoreVersions")["data"]
               if v["attributes"]["appVersionState"] in ("PREPARE_FOR_SUBMISSION", "REJECTED", "METADATA_REJECTED", "DEVELOPER_REJECTED"))["id"]
build = next(b for b in asc("GET", f"/v1/builds?filter[app]={APP}&filter[version]={META['build']}&filter[preReleaseVersion.version]={META['version']}")["data"]
             if b["attributes"]["processingState"] == "VALID")["id"]
patch("appStoreVersions", version,
      {"versionString": META["version"], "copyright": META["copyright"], "releaseType": "AFTER_APPROVAL"})
patch("appStoreVersions", version, relationships={"build": ref("builds", build)})
patch("apps", APP, {"contentRightsDeclaration": META["contentRights"]})

info = asc("GET", f"/v1/apps/{APP}/appInfos")["data"][0]["id"]
patch("appInfos", info, relationships={"primaryCategory": ref("appCategories", META["category"])})
loc = asc("GET", f"/v1/appInfos/{info}/appInfoLocalizations")["data"][0]["id"]
patch("appInfoLocalizations", loc, {"subtitle": META["subtitle"], "privacyPolicyUrl": META["privacyPolicyUrl"]})
patch("ageRatingDeclarations", info, META["ageRating"])

vloc = asc("GET", f"/v1/appStoreVersions/{version}/appStoreVersionLocalizations")["data"][0]["id"]
patch("appStoreVersionLocalizations", vloc, {k: META[k] for k in ("description", "keywords", "supportUrl", "marketingUrl", "promotionalText")})

other = asc("GET", f"/v1/apps/{REVIEW_CONTACT_APP}/appStoreVersions?limit=1")["data"][0]["id"]
contact = asc("GET", f"/v1/appStoreVersions/{other}/appStoreReviewDetail")["data"]["attributes"]
review = {k: contact[k] for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")}
review |= {"demoAccountRequired": False, "notes": META["reviewNotes"]}
detail = asc("GET", f"/v1/appStoreVersions/{version}/appStoreReviewDetail").get("data")
if detail:
    patch("appStoreReviewDetails", detail["id"], review)
else:
    asc("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": review,
        "relationships": {"appStoreVersion": ref("appStoreVersions", version)}}})

# 截图：内容没变就不重传。
sets = asc("GET", f"/v1/appStoreVersionLocalizations/{vloc}/appScreenshotSets")["data"]
sid = next((s["id"] for s in sets if s["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None) or asc(
    "POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
    "relationships": {"appStoreVersionLocalization": ref("appStoreVersionLocalizations", vloc)}}})["data"]["id"]
files = sorted((ROOT / "store/screenshots").glob("*.png"))
sums = [hashlib.md5(f.read_bytes()).hexdigest() for f in files]
old = asc("GET", f"/v1/appScreenshotSets/{sid}/appScreenshots")["data"]
if [o["attributes"]["sourceFileChecksum"] for o in old] != sums:
    for o in old: asc("DELETE", f"/v1/appScreenshots/{o['id']}")
    for f, md5 in zip(files, sums):
        data = f.read_bytes()
        shot = asc("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots", "attributes": {"fileName": f.name, "fileSize": len(data)},
            "relationships": {"appScreenshotSet": ref("appScreenshotSets", sid)}}})["data"]
        for op in shot["attributes"]["uploadOperations"]:
            chunk = data[op["offset"]:op["offset"] + op["length"]]
            urllib.request.urlopen(urllib.request.Request(op["url"], chunk, {h["name"]: h["value"] for h in op["requestHeaders"]}, method=op["method"]))
        patch("appScreenshots", shot["id"], {"uploaded": True, "sourceFileChecksum": md5})
print(f"已填好 {META['version']}（{META['build']}），截图 {len(files)} 张")
