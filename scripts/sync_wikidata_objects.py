#!/usr/bin/env python3
"""
Fetches all City of Riverside Landmark Objects (P1435 = Q142200466) from Wikidata
and merges descriptions/metadata from the Old Riverside Foundation Google Sheet
("Object ##" rows in the landmarks tab, ignoring columns L-P) into
RiversideLandmarks/Resources/landmark_objects.json.

Special handling:
- Missing objects: detected when a current P276 (location) statement has Wikidata
  "unknown value" (blank node / genid) OR when Google Sheet column Q == "Missing".
- Delisted/relocated objects (e.g., CLO27 Fairmount Park Carousel): detected via
  P582 (end time) on P1435. Coordinates are strictly filtered to Riverside's
  bounding box so former Riverside sites are shown and out-of-state locations
  (such as Flint, Michigan) are never mapped.
"""
import csv
import io
import json
import os
import re
import subprocess
import sys
import urllib.parse

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OBJECTS_PATH = os.path.join(REPO_ROOT, "RiversideLandmarks", "Resources", "landmark_objects.json")

DEFAULT_SHEET_ID = "10H6Kh0QgUJSbCGKN2HfJm7O5rCqjemZuxA2OCK9k5HI"
LANDMARKS_GID = "1114428680"
MISSION_INN_QID = "Q1920529"

# Generous Riverside city/metro bounding box to exclude out-of-state relocations (e.g. Flint, MI)
RIVERSIDE_LAT_MIN, RIVERSIDE_LAT_MAX = 33.75, 34.15
RIVERSIDE_LON_MIN, RIVERSIDE_LON_MAX = -117.65, -117.15

SPARQL_QUERY = """
SELECT ?item ?itemLabel ?itemDescription ?inv ?start ?end
       ?loc ?locLabel ?locStart ?locEnd
       ?coord ?coordStart ?coordEnd
       ?img ?inception ?creatorLabel ?article
WHERE {
  ?item p:P1435 ?st .
  ?st ps:P1435 wd:Q142200466 .
  OPTIONAL { ?st pq:P217 ?inv . }
  OPTIONAL { ?st pq:P580 ?start . }
  OPTIONAL { ?st pq:P582 ?end . }
  OPTIONAL {
    ?item p:P276 ?locSt .
    ?locSt ps:P276 ?loc .
    OPTIONAL { ?locSt pq:P580 ?locStart . }
    OPTIONAL { ?locSt pq:P582 ?locEnd . }
  }
  OPTIONAL {
    ?item p:P625 ?coordSt .
    ?coordSt ps:P625 ?coord .
    OPTIONAL { ?coordSt pq:P580 ?coordStart . }
    OPTIONAL { ?coordSt pq:P582 ?coordEnd . }
  }
  OPTIONAL { ?item wdt:P18 ?img . }
  OPTIONAL { ?item wdt:P571 ?inception . }
  OPTIONAL { ?item wdt:P170 ?creator . }
  OPTIONAL {
    ?article schema:about ?item ;
             schema:isPartOf <https://en.wikipedia.org/> .
  }
  SERVICE wikibase:label { bd:serviceParam wikibase:language "en". }
}
ORDER BY ?inv
"""


def parse_wkt_point(wkt: str) -> tuple[float, float] | None:
    m = re.match(r"Point\(\s*([+-]?\d+(?:\.\d+)?)\s+([+-]?\d+(?:\.\d+)?)\s*\)", wkt.strip(), re.I)
    if not m:
        return None
    lon, lat = float(m.group(1)), float(m.group(2))
    return (lat, lon)


def is_in_riverside(lat: float, lon: float) -> bool:
    return RIVERSIDE_LAT_MIN <= lat <= RIVERSIDE_LAT_MAX and RIVERSIDE_LON_MIN <= lon <= RIVERSIDE_LON_MAX


def iso_date_prefix(val: str | None) -> str | None:
    if not val:
        return None
    s = val.strip()
    m = re.match(r"^[+-]?(\d{4}-\d{2}-\d{2})", s)
    if m:
        return m.group(1)
    m2 = re.match(r"^[+-]?(\d{4})", s)
    return m2.group(1) if m2 else None


def commons_thumb_url(raw_url: str | None, width: int = 900) -> str | None:
    if not raw_url:
        return None
    # Wikidata P18 returns http://commons.wikimedia.org/wiki/Special:FilePath/<Filename>
    s = raw_url.strip()
    if s.startswith("http://"):
        s = "https://" + s[len("http://"):]
    if "Special:FilePath/" in s and "width=" not in s:
        sep = "&" if "?" in s else "?"
        s = f"{s}{sep}width={width}"
    return s


def fetch_wikidata_objects() -> dict:
    out = subprocess.check_output(
        [
            "/usr/bin/curl",
            "-sfSL",
            "-H",
            "Accept: application/sparql-results+json",
            "-H",
            "User-Agent: RiversideLandmarks-iOS/1.0 (https://github.com/JosiahDub/landmarks-app-ios)",
            "--data-urlencode",
            f"query={SPARQL_QUERY}",
            "https://query.wikidata.org/sparql",
        ],
        timeout=45,
    )
    return json.loads(out.decode("utf-8"))


def fetch_sheet_object_overrides(sheet_id: str) -> dict[int, dict]:
    urls = [
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/export?format=csv&gid={LANDMARKS_GID}",
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/gviz/tq?tqx=out:csv&gid={LANDMARKS_GID}",
        f"https://docs.google.com/spreadsheets/d/{sheet_id}/gviz/tq?tqx=out:csv&sheet=landmarks",
    ]
    csv_text = None
    for url in urls:
        try:
            out = subprocess.check_output(
                ["/usr/bin/curl", "-sfSL", "-A", "Mozilla/5.0 (compatible; RiversideLandmarks-iOS/1.0)", url],
                timeout=30,
            )
            text = out.decode("utf-8-sig")
            if not text.lstrip().startswith("<") and "ServiceLogin" not in text:
                csv_text = text
                break
        except Exception:
            continue

    if not csv_text:
        print("[sync_wikidata_objects] WARNING: Could not fetch Google Sheet overrides.", file=sys.stderr)
        return {}

    rows = [r for r in csv.reader(io.StringIO(csv_text)) if any(c.strip() for c in r)]
    if len(rows) < 2:
        return {}

    header = [h.strip().lower() for h in rows[0]]

    def find_col(pattern: str, fallback: int) -> int:
        rx = re.compile(pattern, re.IGNORECASE)
        for idx, col in enumerate(header):
            if rx.search(col):
                return idx
        return fallback if fallback < len(header) else -1

    col_num = 0
    col_historic = find_col(r"historic(al)?\s*name", 1)
    col_current = find_col(r"current\s*name", 2)
    col_location = find_col(r"^location$", 4)
    col_year = find_col(r"^year$", 6)
    col_creator = find_col(r"^creator$", 7)
    col_type = find_col(r"^type$", 9)
    col_desc = find_col(r"^(description|summary|desc)$", 10)
    col_status = find_col(r"^status$", 16)

    # Columns L-P (indices 11-15: Open to Public, Tours, ADA, Restrooms, Website) are explicitly ignored for Objects.
    overrides: dict[int, dict] = {}
    for row in rows[1:]:
        if col_num >= len(row):
            continue
        raw_a = row[col_num].strip()
        m = re.match(r"^object\s*#?\s*(\d+)$", raw_a, re.I)
        if not m:
            continue
        num = int(m.group(1))

        def cell(idx: int) -> str | None:
            if 0 <= idx < len(row):
                v = row[idx].strip()
                return v if v else None
            return None

        overrides[num] = {
            "historicName": cell(col_historic),
            "currentName": cell(col_current),
            "location": cell(col_location),
            "year": cell(col_year),
            "creator": cell(col_creator),
            "objectType": cell(col_type),
            "description": cell(col_desc),
            "status": cell(col_status),
        }

    return overrides


def parse_object_number(inv: str | None) -> int | None:
    if not inv:
        return None
    m = re.search(r"(\d+)", inv)
    return int(m.group(1)) if m else None


def build_objects(sparql_data: dict, sheet_overrides: dict[int, dict]) -> list[dict]:
    grouped: dict[str, dict] = {}
    for b in sparql_data.get("results", {}).get("bindings", []):
        item_uri = b["item"]["value"]
        qid = item_uri.rsplit("/", 1)[-1]
        rec = grouped.setdefault(
            qid,
            {
                "qid": qid,
                "label": "",
                "desc": None,
                "inv": None,
                "start": None,
                "end": None,
                "locs": [],
                "coords": [],
                "img": None,
                "inception": None,
                "creators": [],
                "wiki": None,
            },
        )
        if "itemLabel" in b and b["itemLabel"]["value"]:
            rec["label"] = b["itemLabel"]["value"].strip()
        if "itemDescription" in b and b["itemDescription"]["value"]:
            rec["desc"] = b["itemDescription"]["value"].strip()
        if "inv" in b and b["inv"]["value"]:
            rec["inv"] = b["inv"]["value"].strip()
        if "start" in b and not rec["start"]:
            rec["start"] = iso_date_prefix(b["start"]["value"])
        if "end" in b and not rec["end"]:
            rec["end"] = iso_date_prefix(b["end"]["value"])
        if "img" in b and not rec["img"]:
            rec["img"] = commons_thumb_url(b["img"]["value"])
        if "inception" in b and not rec["inception"]:
            rec["inception"] = iso_date_prefix(b["inception"]["value"])
        if "creatorLabel" in b:
            cl = b["creatorLabel"]["value"].strip()
            if cl and cl not in rec["creators"]:
                rec["creators"].append(cl)
        if "article" in b and not rec["wiki"]:
            rec["wiki"] = b["article"]["value"].strip()

        if "loc" in b:
            lv = b["loc"]
            is_unknown = lv.get("type") == "bnode" or "/.well-known/genid/" in lv.get("value", "")
            lqid = None if is_unknown else lv["value"].rsplit("/", 1)[-1]
            llabel = "Unknown" if is_unknown else b.get("locLabel", {}).get("value", "").strip()
            lstart = iso_date_prefix(b.get("locStart", {}).get("value"))
            lend = iso_date_prefix(b.get("locEnd", {}).get("value"))
            entry = {
                "wikidataId": lqid,
                "name": llabel,
                "isUnknown": is_unknown,
                "startDate": lstart,
                "endDate": lend,
            }
            if entry not in rec["locs"]:
                rec["locs"].append(entry)

        if "coord" in b:
            pt = parse_wkt_point(b["coord"]["value"])
            if pt:
                lat, lon = pt
                cstart = iso_date_prefix(b.get("coordStart", {}).get("value"))
                cend = iso_date_prefix(b.get("coordEnd", {}).get("value"))
                entry = {
                    "lat": round(lat, 6),
                    "lon": round(lon, 6),
                    "startDate": cstart,
                    "endDate": cend,
                    "inRiverside": is_in_riverside(lat, lon),
                }
                if entry not in rec["coords"]:
                    rec["coords"].append(entry)

    results = []
    for qid, rec in grouped.items():
        inv = rec["inv"]
        obj_num = parse_object_number(inv)
        sheet = sheet_overrides.get(obj_num, {}) if obj_num is not None else {}

        # Determine Mission Inn membership (current or former P276 == Q1920529)
        is_mission_inn = any(l["wikidataId"] == MISSION_INN_QID for l in rec["locs"])
        if not is_mission_inn and (sheet.get("location") or "").strip().lower() == "mission inn":
            is_mission_inn = True

        # Detect Missing status (current un-ended unknown-value P276 OR sheet status == Missing)
        unknown_loc = next((l for l in rec["locs"] if l["isUnknown"] and not l["endDate"]), None)
        sheet_is_missing = (sheet.get("status") or "").strip().lower() == "missing"

        # Detect Delisted status (P582 end time on P1435)
        is_delisted = bool(rec["end"])

        if is_delisted:
            status = "delisted"
        elif unknown_loc is not None or sheet_is_missing:
            status = "missing"
        else:
            status = "active"

        # Resolve current vs former locations cleanly
        current_locs = [l for l in rec["locs"] if not l["endDate"] and not l["isUnknown"]]
        former_locs = [l for l in rec["locs"] if l["endDate"] and not l["isUnknown"]]
        # Sort location history chronologically
        location_history = sorted(
            [
                {
                    "name": "Location Unknown" if l["isUnknown"] else l["name"],
                    "wikidataId": l["wikidataId"],
                    "startDate": l["startDate"],
                    "endDate": l["endDate"],
                    "isUnknown": l["isUnknown"],
                }
                for l in rec["locs"]
            ],
            key=lambda x: (x["startDate"] or "0000", x["endDate"] or "9999"),
        )

        missing_since = unknown_loc["startDate"] if unknown_loc else None
        if not missing_since and status == "missing" and former_locs:
            missing_since = former_locs[-1]["endDate"]

        former_location_name = None
        if is_delisted:
            # For CLO27 Fairmount Park Carousel, show Fairmount Park as former location (not Flint, MI)
            if obj_num == 27:
                former_location_name = "Fairmount Park"
            elif former_locs:
                former_location_name = former_locs[-1]["name"]
        elif former_locs:
            former_location_name = former_locs[-1]["name"]

        if status == "missing":
            current_location_name = "Location Unknown"
            current_location_qid = None
        elif is_delisted:
            # Intentionally do NOT highlight current out-of-state location as an active Riverside location
            current_location_name = former_location_name or "Former Riverside Location"
            current_location_qid = None
        elif current_locs:
            current_location_name = current_locs[0]["name"]
            current_location_qid = current_locs[0]["wikidataId"]
        else:
            sheet_loc = sheet.get("location")
            if sheet_loc and sheet_loc.lower() != "unknown":
                current_location_name = sheet_loc
            else:
                current_location_name = None
            current_location_qid = None

        # Filter coordinates STRICTLY to Riverside bounding box (never Flint, Michigan!)
        riverside_coords = [c for c in rec["coords"] if c["inRiverside"]]
        # Prefer current Riverside coords if any; otherwise keep former Riverside coords (e.g. CLO27)
        active_rv_coords = [c for c in riverside_coords if not c["endDate"]]
        if active_rv_coords and not is_delisted:
            chosen_coords = active_rv_coords
            is_former_coord = False
        elif riverside_coords:
            chosen_coords = riverside_coords
            is_former_coord = is_delisted or all(bool(c["endDate"]) for c in riverside_coords)
        else:
            chosen_coords = []
            is_former_coord = False

        clean_coords = [
            {"lat": c["lat"], "lon": c["lon"], "label": None}
            for c in chosen_coords
        ]

        # Build creator & year strings (prefer sheet's richer curated strings when present)
        wd_creator = "; ".join(rec["creators"]) if rec["creators"] else None
        creator = sheet.get("creator") or wd_creator
        wd_year = rec["inception"][:4] if rec["inception"] else None
        year = sheet.get("year") or wd_year

        name = rec["label"] or sheet.get("historicName") or qid
        historic_name = sheet.get("historicName")
        description = sheet.get("description") or ""
        object_type = sheet.get("objectType")

        results.append(
            {
                "id": qid,
                "inventoryNumber": inv,
                "objectNumber": obj_num,
                "name": name,
                "historicName": historic_name,
                "objectType": object_type,
                "description": description,
                "wikidataDescription": rec["desc"],
                "year": year,
                "creator": creator,
                "designationDate": rec["start"],
                "delistedDate": rec["end"],
                "status": status,
                "isMissionInnCollection": is_mission_inn,
                "currentLocationName": current_location_name,
                "currentLocationWikidataId": current_location_qid,
                "formerLocationName": former_location_name,
                "missingSince": missing_since,
                "locationHistory": location_history,
                "coordinates": clean_coords,
                "isFormerCoordinate": is_former_coord,
                "imageUrl": rec["img"],
                "wikidataId": qid,
                "wikidataUrl": f"https://www.wikidata.org/wiki/{qid}",
                "wikipediaUrl": rec["wiki"],
            }
        )

    results.sort(key=lambda x: (x["objectNumber"] if x["objectNumber"] is not None else 9999, x["name"].lower()))
    return results


def main():
    print("Querying Wikidata for City of Riverside Objects (Q142200466)...")
    sparql_data = fetch_wikidata_objects()
    print("Fetching Google Sheet 'Object ##' descriptions...")
    sheet_overrides = fetch_sheet_object_overrides(DEFAULT_SHEET_ID)
    print(f"Loaded {len(sheet_overrides)} object rows from Google Sheet.")

    objects = build_objects(sparql_data, sheet_overrides)
    with open(OBJECTS_PATH, "w", encoding="utf-8") as f:
        json.dump(objects, f, indent=2, ensure_ascii=False)
        f.write("\n")

    active_cnt = sum(1 for o in objects if o["status"] == "active")
    missing_cnt = sum(1 for o in objects if o["status"] == "missing")
    delisted_cnt = sum(1 for o in objects if o["status"] == "delisted")
    mi_cnt = sum(1 for o in objects if o["isMissionInnCollection"])
    coord_cnt = sum(1 for o in objects if o["coordinates"])
    desc_cnt = sum(1 for o in objects if o["description"])

    print(f"\nWrote {len(objects)} landmark objects to {OBJECTS_PATH}:")
    print(f"  Status: {active_cnt} active, {missing_cnt} missing, {delisted_cnt} delisted")
    print(f"  Mission Inn Collection: {mi_cnt}")
    print(f"  With Riverside map coordinates: {coord_cnt}")
    print(f"  With ORF Google Sheet descriptions: {desc_cnt}")
    for o in objects:
        badge = o["inventoryNumber"] or "UNNUM"
        coords = f"{len(o['coordinates'])}pt" + ("(former)" if o["isFormerCoordinate"] else "")
        print(f"  {badge:<6} | {o['status']:<8} | MI:{'Y' if o['isMissionInnCollection'] else 'N'} | {coords:<12} | {o['name']}")


if __name__ == "__main__":
    main()
