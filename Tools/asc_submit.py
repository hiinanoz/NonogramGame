#!/usr/bin/env python3
"""App Store sürümünü (ör. 1.3.0) ve gönderilmeyi bekleyen Game Center sıralamalarını
tek bir inceleme gönderiminde Apple'a yollar.

Önce denetler: sürüm düzenlenebilir durumda mı, bağlı derleme beklenen numara mı, derleme işlenmiş mi.
Bir öğe eklenemezse GÖNDERMEZ (yarım gönderim olmasın).

Kullanım (iş akışında):  ASC_KEY_ID=… ASC_ISSUER_ID=… ASC_PRIVATE_KEY=… python3 Tools/asc_submit.py 1.3.0 146
"""
import json
import sys
import urllib.error
import urllib.request

from asc_subscriptions import API, BUNDLE_ID, call, token

V2 = API.replace("/v1", "/v2")
SUBMITTABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")


def post(path, body, method="POST"):
    """Hata gövdesini de döndüren POST/PATCH (Apple'ın açıklaması günlükte görünsün)."""
    request = urllib.request.Request(
        path if path.startswith("http") else API + path, method=method, data=json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {token()}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request) as response:
            raw = response.read()
            return json.loads(raw) if raw else {}, None
    except urllib.error.HTTPError as error:
        return None, f"{error.code}: {error.read().decode()[:800]}"


def item(submission_id, relation, kind, target_id):
    return {"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": submission_id}},
        relation: {"data": {"type": kind, "id": target_id}}}}}


def main(version, expected_build):
    app_id = call("GET", f"/apps?filter[bundleId]={BUNDLE_ID}")["data"][0]["id"]
    versions = call("GET", f"/apps/{app_id}/appStoreVersions?filter[versionString]={version}"
                           f"&filter[platform]=IOS")["data"]
    if not versions:
        sys.exit(f"{version} sürümü yok")
    store_version = versions[0]
    state = store_version["attributes"]["appStoreState"]
    print(f"Sürüm {version}: {state}, yayın: {store_version['attributes'].get('releaseType')}")
    if state not in SUBMITTABLE:
        sys.exit(f"Sürüm gönderilebilir durumda değil ({state})")

    build = call("GET", f"/appStoreVersions/{store_version['id']}/build", tolerant=True).get("data")
    if not build:
        sys.exit("Sürüme bağlı derleme yok")
    number = build["attributes"].get("version")
    print(f"Bağlı derleme: {number} ({build['attributes'].get('processingState')})")
    if number != expected_build or build["attributes"].get("processingState") != "VALID":
        sys.exit(f"Beklenen derleme {expected_build} değil ya da işlenmemiş; gönderilmedi")

    # Gönderilmeyi bekleyen sıralama sürümleri
    detail = call("GET", f"/apps/{app_id}/gameCenterDetail", tolerant=True).get("data")
    pending = []
    if detail:
        boards = call("GET", f"/gameCenterDetails/{detail['id']}/gameCenterLeaderboards?limit=200")["data"]
        for board in boards:
            if board["attributes"].get("archived"):
                continue
            res = call("GET", f"{V2}/gameCenterLeaderboards/{board['id']}/versions?limit=10", tolerant=True)
            for board_version in res.get("data", []):
                if board_version["attributes"].get("state") == "PREPARE_FOR_SUBMISSION":
                    pending.append((board["attributes"]["vendorIdentifier"], board_version["id"]))
    print(f"Gönderilecek sıralamalar: {', '.join(v for v, _ in pending) or 'yok'}")

    # Açık (henüz gönderilmemiş) bir gönderim varsa onu kullan
    subs = call("GET", f"/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS&limit=20")["data"]
    open_sub = next((s for s in subs if s["attributes"].get("state") in ("READY_FOR_REVIEW",)), None)
    if open_sub:
        submission_id = open_sub["id"]
        print(f"Açık gönderim kullanılıyor: {submission_id}")
    else:
        created, error = post("/reviewSubmissions", {"data": {"type": "reviewSubmissions",
            "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})
        if error:
            sys.exit(f"Gönderim oluşturulamadı: {error}")
        submission_id = created["data"]["id"]
        print(f"Gönderim oluşturuldu: {submission_id}")

    existing = call("GET", f"/reviewSubmissions/{submission_id}/items?limit=50", tolerant=True).get("data", [])
    print(f"Gönderimde zaten {len(existing)} öğe var")

    failures = []
    _, error = post("/reviewSubmissionItems",
                    item(submission_id, "appStoreVersion", "appStoreVersions", store_version["id"]))
    print(f"Uygulama sürümü {version}: {'eklendi' if not error else error}")
    if error:
        failures.append(f"uygulama sürümü: {error}")
    for vendor_id, version_id in pending:
        _, error = post("/reviewSubmissionItems",
                        item(submission_id, "gameCenterLeaderboardVersion", "gameCenterLeaderboardVersions",
                             version_id))
        print(f"{vendor_id}: {'eklendi' if not error else error}")
        if error:
            failures.append(f"{vendor_id}: {error}")

    items = call("GET", f"/reviewSubmissions/{submission_id}/items?limit=50", tolerant=True).get("data", [])
    print(f"Gönderimdeki öğe sayısı: {len(items)}")
    # Açık gönderimde zaten bulunan öğeler yeniden eklenirken hata verir; sayı tutuyorsa sorun yok
    if len(items) < 1 + len(pending):
        sys.exit(f"Beklenen {1 + len(pending)} öğe yerine {len(items)} var; incelemeye GÖNDERİLMEDİ:\n"
                 + "\n".join(failures))

    _, error = post(f"/reviewSubmissions/{submission_id}", {"data": {
        "type": "reviewSubmissions", "id": submission_id, "attributes": {"submitted": True}}}, method="PATCH")
    if error:
        sys.exit(f"İncelemeye gönderilemedi: {error}")
    print(f"İncelemeye gönderildi: {submission_id} ({len(items)} öğe)")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
