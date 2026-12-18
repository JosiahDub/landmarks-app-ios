#!/usr/bin/env python3
"""
Pulls the latest landmark historic names, descriptions, visitor fields (open, tours,
ADA, restrooms, website) and creator bios directly from the Old Riverside Foundation
Google Sheet into RiversideLandmarks/Resources/landmarks.json and creators.json.
"""
import csv
import io
import json
import os
import re
import subprocess
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANDMARKS_PATH = os.path.join(REPO_ROOT, "RiversideLandmarks", "Resources", "landmarks.json")
CREATORS_PATH = os.path.join(REPO_ROOT, "RiversideLandmarks", "Resources", "creators.json")
DISTRICTS_PATH = os.path.join(REPO_ROOT, "RiversideLandmarks", "Resources", "historic_districts.json")
OBJECTS_PATH = os.path.join(REPO_ROOT, "RiversideLandmarks", "Resources", "landmark_objects.json")

DEFAULT_SHEET_ID = "10H6Kh0QgUJSbCGKN2HfJm7O5rCqjemZuxA2OCK9k5HI"
LANDMARKS_GID = "1114428680"


def load_sheet_id() -> str:
    if os.environ.get("GOOGLE_SHEET_ID"):
        return os.environ["GOOGLE_SHEET_ID"].strip()
    for candidate in [
        os.path.join(REPO_ROOT, ".env.local"),
        os.path.join(REPO_ROOT, ".env"),
    ]:
        if os.path.exists(candidate):
            with open(candidate, "r", encoding="utf-8") as f:
                for line in f:
                    line = line.strip()
                    if line.startswith("GOOGLE_SHEET_ID="):
                        return line.split("=", 1)[1].strip().strip('"').strip("'")
    return DEFAULT_SHEET_ID


def fetch_csv(urls: list[str]) -> str | None:
    for url in urls:
        try:
            out = subprocess.check_output(
                [
                    "/usr/bin/curl",
                    "-sfSL",
                    "-A",
                    "Mozilla/5.0 (compatible; RiversideLandmarks-iOS/1.0)",
                    url,
                ],
                timeout=30,
            )
            text = out.decode("utf-8-sig")
            stripped = text.lstrip()
            if (
                not stripped.startswith("<!DOCTYPE html")
                and not stripped.startswith("<html")
                and "accounts.google.com/ServiceLogin" not in text
            ):
                return text
        except Exception:
            continue
    return None


def parse_bool(val: str | None) -> bool:
    if not val:
        return False
    return val.strip().lower() in ("true", "yes", "y", "1")


def parse_website(val: str | None) -> str | None:
    if not val:
        return None
    s = val.strip()
    return s if s else None


def find_col(header: list[str], pattern: str) -> int:
    rx = re.compile(pattern, re.IGNORECASE)
    for idx, col in enumerate(header):
        if rx.search(col):
            return idx
    return -1


def sync_landmarks(sheet_id: str) -> int:
    urls = [
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/export?format=csv&gid={LANDMARKS_GID}",
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/gviz/tq?tqx=out:csv&gid={LANDMARKS_GID}",
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/gviz/tq?tqx=out:csv&sheet=landmarks",
    ]
    csv_text = fetch_csv(urls)
    if not csv_text:
        print("[Google Sheet Sync] WARNING: Unable to fetch landmarks CSV.", file=sys.stderr)
        return 0

    rows = [r for r in csv.reader(io.StringIO(csv_text)) if any(c.strip() for c in r)]
    if len(rows) < 2:
        print("[Google Sheet Sync] WARNING: Landmarks CSV had fewer than 2 rows.", file=sys.stderr)
        return 0

    header = [h.strip().lower() for h in rows[0]]
    number_idx = find_col(header, r"^(city landmark number|number|ref|refnumber|id|landmark\s*#?|#)$")
    if number_idx == -1 and rows[1][0].strip().isdigit():
        number_idx = 0

    historic_name_idx = find_col(header, r"historic(al)?\s*name")
    if historic_name_idx == -1 and len(header) > 1:
        historic_name_idx = 1

    desc_idx = find_col(header, r"^(description|summary|desc|historical\s*summary)$")
    if desc_idx == -1 and len(header) > 9:
        desc_idx = 9
    elif desc_idx == -1 and len(header) > 2:
        desc_idx = 2

    open_idx = find_col(header, r"open\s*to\s*(the\s*)?public")
    if open_idx == -1 and len(header) > 10:
        open_idx = 10

    tours_idx = find_col(header, r"tour")
    if tours_idx == -1 and len(header) > 11:
        tours_idx = 11

    ada_idx = find_col(header, r"(ada|wheelchair|accessib)")
    if ada_idx == -1 and len(header) > 12:
        ada_idx = 12

    restrooms_idx = find_col(header, r"(restroom|bathroom|toilet)")
    if restrooms_idx == -1 and len(header) > 13:
        restrooms_idx = 13

    website_idx = find_col(header, r"(website|url|web)")
    if website_idx == -1 and len(header) > 14:
        website_idx = 14

    location_idx = find_col(header, r"^location$")
    if location_idx == -1 and len(header) > 4:
        location_idx = 4

    year_idx = find_col(header, r"^year$")
    if year_idx == -1 and len(header) > 6:
        year_idx = 6

    creator_idx = find_col(header, r"^creator$")
    if creator_idx == -1 and len(header) > 7:
        creator_idx = 7

    type_idx = find_col(header, r"^type$")
    if type_idx == -1 and len(header) > 9:
        type_idx = 9

    status_idx = find_col(header, r"^status$")
    if status_idx == -1 and len(header) > 16:
        status_idx = 16

    by_ref = {}
    objects_by_num = {}
    for row in rows[1:]:
        if number_idx >= len(row):
            continue
        raw_num = row[number_idx].strip()
        if not raw_num:
            continue

        def cell(idx: int) -> str | None:
            return row[idx] if 0 <= idx < len(row) else None

        obj_match = re.match(r"^object\s*#?\s*(\d+)$", raw_num, re.IGNORECASE)
        if obj_match:
            # Columns L-P (openToPublic, tours, ADA, restrooms, website) do not apply to Objects.
            obj_num = int(obj_match.group(1))
            objects_by_num[obj_num] = {
                "historicName": (cell(historic_name_idx) or "").strip() or None,
                "location": (cell(location_idx) or "").strip() or None,
                "year": (cell(year_idx) or "").strip() or None,
                "creator": (cell(creator_idx) or "").strip() or None,
                "objectType": (cell(type_idx) or "").strip() or None,
                "description": cell(desc_idx),
                "status": (cell(status_idx) or "").strip() or None,
            }
            continue

        try:
            num = int(raw_num)
        except ValueError:
            continue

        by_ref[num] = {
            "historicName": (cell(historic_name_idx) or "").strip() or None,
            "description": cell(desc_idx),
            "openToPublic": parse_bool(cell(open_idx)),
            "offersTours": parse_bool(cell(tours_idx)),
            "adaAccessible": parse_bool(cell(ada_idx)),
            "hasRestrooms": parse_bool(cell(restrooms_idx)),
            "website": parse_website(cell(website_idx)),
        }

    with open(LANDMARKS_PATH, "r", encoding="utf-8") as f:
        landmarks = json.load(f)

    updated = 0
    changed_descriptions = 0
    for lm in landmarks:
        ref = lm.get("refNumber") or (int(lm["ref"]) if str(lm.get("ref", "")).isdigit() else None)
        if ref in by_ref:
            rec = by_ref[ref]
            if rec["historicName"]:
                lm["name"] = rec["historicName"]
                lm["historicName"] = rec["historicName"]
            if rec["description"] is not None:
                if lm.get("description") != rec["description"]:
                    changed_descriptions += 1
                lm["description"] = rec["description"]
            lm["openToPublic"] = rec["openToPublic"]
            lm["offersTours"] = rec["offersTours"]
            lm["adaAccessible"] = rec["adaAccessible"]
            lm["hasRestrooms"] = rec["hasRestrooms"]
            lm["website"] = rec["website"]
            updated += 1

    with open(LANDMARKS_PATH, "w", encoding="utf-8") as f:
        json.dump(landmarks, f, indent=2, ensure_ascii=False)
        f.write("\n")

    print(f"[Google Sheet Sync] Synced {updated} landmarks ({changed_descriptions} descriptions changed).")

    if objects_by_num and os.path.exists(OBJECTS_PATH):
        with open(OBJECTS_PATH, "r", encoding="utf-8") as f:
            objects = json.load(f)
        obj_updated = 0
        for obj in objects:
            num = obj.get("objectNumber")
            if num in objects_by_num:
                rec = objects_by_num[num]
                if rec["historicName"]:
                    obj["historicName"] = rec["historicName"]
                if rec["description"] is not None:
                    obj["description"] = rec["description"].strip()
                if rec["year"]:
                    obj["year"] = rec["year"]
                if rec["creator"]:
                    obj["creator"] = rec["creator"]
                if rec["objectType"]:
                    obj["objectType"] = rec["objectType"]
                if rec["status"] and rec["status"].lower() == "missing" and obj.get("status") != "delisted":
                    obj["status"] = "missing"
                    obj["currentLocationName"] = "Location Unknown"
                obj_updated += 1
        with open(OBJECTS_PATH, "w", encoding="utf-8") as f:
            json.dump(objects, f, indent=2, ensure_ascii=False)
            f.write("\n")
        print(f"[Google Sheet Sync] Synced {obj_updated} landmark objects in landmark_objects.json.")

    return updated


def sync_creators(sheet_id: str) -> int:
    urls = [
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/gviz/tq?tqx=out:csv&sheet=creators",
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/export?format=csv&sheet=creators",
    ]
    csv_text = fetch_csv(urls)
    if not csv_text:
        print("[Google Sheet Sync] WARNING: Unable to fetch creators CSV.", file=sys.stderr)
        return 0

    rows = [r for r in csv.reader(io.StringIO(csv_text)) if any(c.strip() for c in r)]
    if len(rows) < 2:
        return 0

    header = [h.strip().lower() for h in rows[0]]
    col_shortcode = find_col(header, r"shortcode")
    col_display = find_col(header, r"display\s*name")
    col_wikidata = find_col(header, r"wikidata\s*name")
    col_firm = find_col(header, r"firm")
    col_years = find_col(header, r"year")
    col_role = find_col(header, r"role")
    col_bio = find_col(header, r"(bio|description|summary)")

    creators = []
    for row in rows[1:]:
        def cell(idx: int) -> str:
            return row[idx].strip() if 0 <= idx < len(row) else ""

        shortcode = cell(col_shortcode)
        raw_display = cell(col_display)
        raw_wikidata = cell(col_wikidata)
        raw_firm = cell(col_firm)
        years = cell(col_years)
        role = cell(col_role)
        bio = cell(col_bio)

        display_name = raw_display or raw_firm or raw_wikidata
        if display_name:
            entry = {}
            if shortcode:
                entry["shortcode"] = shortcode
            entry["displayName"] = display_name
            if raw_wikidata:
                entry["wikidataName"] = raw_wikidata
            if raw_firm:
                entry["firm"] = raw_firm
            if years:
                entry["years"] = years
            if role:
                entry["role"] = role
            if bio:
                entry["bio"] = bio
            creators.append(entry)

    if creators:
        with open(CREATORS_PATH, "w", encoding="utf-8") as f:
            json.dump(creators, f, indent=2, ensure_ascii=False)
            f.write("\n")
        print(f"[Google Sheet Sync] Synced {len(creators)} creators.")
    return len(creators)


def sync_historic_districts(sheet_id: str) -> int:
    urls = [
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/gviz/tq?tqx=out:csv&sheet=historic%20districts",
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/export?format=csv&sheet=historic%20districts",
    ]
    csv_text = fetch_csv(urls)
    if not csv_text:
        print("[Google Sheet Sync] WARNING: Unable to fetch historic districts CSV.", file=sys.stderr)
        return 0

    rows = [r for r in csv.reader(io.StringIO(csv_text)) if any(c.strip() for c in r)]
    if not rows:
        return 0

    # Detect whether row 0 is a header row (e.g. "Name", "Description") or already data
    first_col0 = rows[0][0].strip().lower() if rows[0] else ""
    first_col1 = rows[0][1].strip().lower() if len(rows[0]) > 1 else ""
    start_idx = 1 if (first_col0 in ("name", "district", "historic district", "title") and first_col1 in ("description", "summary", "text", "bio")) else 0

    existing_by_key = {}
    if os.path.exists(DISTRICTS_PATH):
        with open(DISTRICTS_PATH, "r", encoding="utf-8") as f:
            for item in json.load(f):
                existing_by_key[item["name"].strip().lower()] = item

    updated = 0
    for row in rows[start_idx:]:
        if len(row) < 2:
            continue
        name = row[0].strip()
        desc = row[1].strip()
        if not name:
            continue
        key = name.lower()
        entry = existing_by_key.get(key, {"name": name})
        entry["name"] = name
        entry["description"] = desc
        existing_by_key[key] = entry
        updated += 1

    districts = sorted(existing_by_key.values(), key=lambda x: x["name"].lower())
    with open(DISTRICTS_PATH, "w", encoding="utf-8") as f:
        json.dump(districts, f, indent=2, ensure_ascii=False)
        f.write("\n")

    print(f"[Google Sheet Sync] Synced {updated} historic district descriptions into historic_districts.json.")
    return updated


if __name__ == "__main__":
    sid = load_sheet_id()
    sync_landmarks(sid)
    sync_creators(sid)
    sync_historic_districts(sid)
