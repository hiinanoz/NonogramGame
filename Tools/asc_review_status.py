#!/usr/bin/env python3
"""App Store Connect'teki inceleme durumunu raporlar (hiçbir şeyi değiştirmez): sürümler ve
durumları, inceleme gönderimleri ve içindekiler, sürüme bağlı yapı, abonelikler ve Game Center.

Kullanım (iş akışında):  ASC_KEY_ID=… ASC_ISSUER_ID=… ASC_PRIVATE_KEY=… python3 Tools/asc_review_status.py
"""
from asc_subscriptions import BUNDLE_ID, call


def attrs(item):
    return item.get("attributes", {}) if item else {}


def main():
    apps = call("GET", f"/apps?filter[bundleId]={BUNDLE_ID}")["data"]
    app = apps[0]
    app_id = app["id"]
    print(f"Uygulama: {attrs(app).get('name')} ({app_id})")

    print("\n== Sürümler ==")
    versions = call("GET", f"/apps/{app_id}/appStoreVersions?limit=6", tolerant=True).get("data", [])
    for v in versions:
        a = attrs(v)
        print(f"- {a.get('versionString')}  durum: {a.get('appStoreState')} / {a.get('appVersionState')}"
              f"  oluşturma: {a.get('createdDate')}  yayın türü: {a.get('releaseType')}")
        build = call("GET", f"/appStoreVersions/{v['id']}/build", tolerant=True).get("data")
        if build:
            b = attrs(build)
            print(f"    yapı: {b.get('version')}  işleme: {b.get('processingState')}  yüklenme: {b.get('uploadedDate')}")
        else:
            print("    yapı: BAĞLI DEĞİL")
        phased = call("GET", f"/appStoreVersions/{v['id']}/appStoreVersionSubmission", tolerant=True).get("data")
        if phased:
            print(f"    (eski tip gönderim kaydı var: {phased['id']})")

    print("\n== İnceleme gönderimleri ==")
    subs = call("GET", f"/reviewSubmissions?filter[app]={app_id}&limit=10", tolerant=True)
    if "error" in subs:
        print(f"okunamadı: {subs['error']}")
    for s in subs.get("data", []):
        a = attrs(s)
        print(f"- {s['id']}  durum: {a.get('state')}  gönderildi: {a.get('submittedDate')}  platform: {a.get('platform')}")
        items = call("GET", f"/reviewSubmissions/{s['id']}/items?limit=20", tolerant=True).get("data", [])
        for item in items:
            ia = attrs(item)
            related = []
            for name, rel in item.get("relationships", {}).items():
                link = (rel.get("links") or {}).get("related") if isinstance(rel, dict) else None
                if not link:
                    continue
                target = call("GET", link, tolerant=True).get("data")
                if target:
                    label = attrs(target).get("vendorIdentifier") or attrs(target).get("versionString") or ""
                    related.append(f"{name}:{target.get('type')} {label}".strip())
            print(f"    öğe: {ia.get('state')}  {', '.join(related)}")

    print("\n== Abonelikler ==")
    groups = call("GET", f"/apps/{app_id}/subscriptionGroups?limit=10", tolerant=True).get("data", [])
    for g in groups:
        print(f"- grup: {attrs(g).get('referenceName')}")
        for s in call("GET", f"/subscriptionGroups/{g['id']}/subscriptions?limit=20", tolerant=True).get("data", []):
            a = attrs(s)
            print(f"    {a.get('productId')}: {a.get('state')}")

    print("\n== Uygulama içi satın almalar ==")
    iaps = call("GET", f"/apps/{app_id}/inAppPurchasesV2?limit=20", tolerant=True)
    for i in iaps.get("data", []):
        a = attrs(i)
        print(f"- {a.get('productId')}: {a.get('state')}")
    if not iaps.get("data"):
        print("- yok")

    print("\n== Game Center ==")
    detail = call("GET", f"/apps/{app_id}/gameCenterDetail", tolerant=True).get("data")
    print("- kayıt var" if detail else "- kayıt yok")
    if detail:
        boards = call("GET", f"/gameCenterDetails/{detail['id']}/gameCenterLeaderboards?limit=50",
                      tolerant=True).get("data", [])
        for board in boards:
            a = attrs(board)
            extra = {k: v for k, v in a.items() if k not in ("referenceName", "vendorIdentifier", "defaultFormatter",
                                                             "submissionType", "scoreSortType", "scoreRangeStart",
                                                             "scoreRangeEnd", "recurrenceStartDate",
                                                             "recurrenceDuration", "recurrenceRule")}
            print(f"- {a.get('vendorIdentifier')}  {extra}")
        if boards:
            print(f"  ilişkiler: {', '.join(boards[-1].get('relationships', {}).keys())}")
            for name, rel in boards[-1].get("relationships", {}).items():
                link = (rel.get("links") or {}).get("related") if isinstance(rel, dict) else None
                if link and "version" in name.lower() or link and "release" in name.lower():
                    res = call("GET", link, tolerant=True)
                    data = res.get("data")
                    items = data if isinstance(data, list) else [data] if data else []
                    print(f"  {name}: {res.get('error') or [(d.get('type'), attrs(d)) for d in items]}")
        gc_rel = call("GET", f"/gameCenterDetails/{detail['id']}", tolerant=True).get("data", {})
        print(f"  gameCenterDetail ilişkileri: {', '.join(gc_rel.get('relationships', {}).keys())}")

    print("\n== Uygulama bilgisi ==")
    infos = call("GET", f"/apps/{app_id}/appInfos", tolerant=True).get("data", [])
    for info in infos:
        a = attrs(info)
        print(f"- durum: {a.get('appStoreState') or a.get('state')}  yaş sınırı: {a.get('appStoreAgeRating')}")


def probe(app_id):
    """Game Center sıralamalarının incelemeye nasıl gönderildiğini anlamak için ham ilişkiler."""
    import json
    print("\n== Ham: onaylı 4 öğeli gönderim ==")
    items = call("GET", "/reviewSubmissions/9ab50797-c23b-49c0-a1cb-5f0bef4f8c3e/items?limit=5", tolerant=True)
    for item in items.get("data", [])[:4]:
        print(json.dumps(item.get("relationships", {}))[:1500])
    detail = call("GET", f"/apps/{app_id}/gameCenterDetail", tolerant=True).get("data")
    if not detail:
        return
    did = detail["id"]
    for path in (f"/gameCenterDetails/{did}/leaderboardReleases?limit=50",
                 f"/gameCenterDetails/{did}/gameCenterAppVersions?limit=5"):
        res = call("GET", path, tolerant=True)
        print(f"\n{path}: {res.get('error') or len(res.get('data', []))}")
        for d in res.get("data", [])[:20]:
            print("  ", d.get("type"), d.get("id"), json.dumps(d.get("attributes")), list(d.get("relationships", {}).keys()))
    res = call("GET", f"https://api.appstoreconnect.apple.com/v2/gameCenterDetails/{did}/gameCenterLeaderboards?limit=50", tolerant=True)
    print(f"\nv2 detail boards: {res.get('error')}")
    res = call("GET", f"/gameCenterDetails/{did}/gameCenterLeaderboardsV2?limit=50", tolerant=True)
    print(f"v1 detail gameCenterLeaderboardsV2: {res.get('error')}")
    for d in res.get("data", [])[:20]:
        print("  ", d.get("type"), d.get("id"), json.dumps(d.get("attributes"))[:200], list(d.get("relationships", {}).keys()))
    rel = detail.get("relationships", {}).get("gameCenterLeaderboardsV2", {})
    print("V2 link:", json.dumps(rel)[:400])
    link = (rel.get("links") or {}).get("related")
    if link:
        res = call("GET", link, tolerant=True)
        print(f"V2 related: {res.get('error') or len(res.get('data', []))}")
        for d in res.get("data", [])[:20]:
            print("  ", d.get("type"), d.get("id"), json.dumps(d.get("attributes"))[:200], json.dumps(d.get("relationships", {}))[:600])


if __name__ == "__main__":
    main()
    probe(call("GET", f"/apps?filter[bundleId]={BUNDLE_ID}")["data"][0]["id"])
