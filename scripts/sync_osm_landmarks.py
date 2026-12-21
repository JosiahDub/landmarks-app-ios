#!/usr/bin/env python3
"""Syncs new City of Riverside landmarks from OpenStreetMap (Overpass API) + Wikidata
into RiversideLandmarks/Resources/landmarks.json.

Preserves existing entries (including curated plaques, historicalImages, and fields)
while adding any newly tagged OSM landmarks (e.g., #156, #157, ...) and refreshing
missing Wikidata/OSM metadata on them.
"""

from __future__ import annotations

import hashlib
import json
import re
import subprocess
import sys
import urllib.parse
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
LANDMARKS_PATH = REPO_ROOT / "RiversideLandmarks" / "Resources" / "landmarks.json"

OVERPASS_ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
]
WIKIDATA_API = "https://www.wikidata.org/w/api.php"
USER_AGENT = "RiversideLandmarks-iOS/1.0 (https://github.com/JosiahDub/landmarks-app-ios)"

# Maps live-verified Wikidata architectural style Q-IDs to ArchitecturalStylesCatalog keys
STYLE_QID_TO_KEY = {
    "Q7270218": "queen_anne",
    "Q529819": "queen_anne",
    "Q2700522": "mission_revival",
    "Q3645460": "spanish_revival",
    "Q463382": "craftsman",
    "Q1268134": "beaux_arts",
    "Q502163": "italian_renaissance",
    "Q5148367": "colonial_revival",
    "Q7851317": "tudor_revival",
    "Q565165": "victorian",
    "Q6840667": "midcentury_modern",
    "Q2130555": "ranch",
    "Q744373": "romanesque",
    "Q186363": "gothic_revival",
    "Q54111": "neoclassical",
    "Q173782": "art_deco",
    "Q928960": "streamline_moderne",
    "Q954879": "churrigueresque",
    "Q615196": "italianate",
    "Q85789444": "french_normandy",
    "Q4743854": "american_foursquare",
    "Q7937337": "mediterranean_revival",
    "Q5021201": "california_bungalow",
    "Q6905299": "monterey_colonial",
    "Q616358": "prairie_school",
}

RIVERSIDE_LANDMARK_DESIGNATION_QID = "Q140544645"
NHL_QID = "Q624232"


def fetch_json(url: str, form_data: dict[str, str] | None = None, timeout: int = 45) -> dict[str, Any]:
    cmd = [
        "curl",
        "-fsSL",
        "--http1.1",
        "--max-time",
        str(timeout),
        "-A",
        USER_AGENT,
        "-H",
        "Accept: application/json",
    ]
    if form_data is not None:
        for key, value in form_data.items():
            cmd.extend(["--data-urlencode", f"{key}={value}"])
    cmd.append(url)
    proc = subprocess.run(cmd, capture_output=True, check=True)
    return json.loads(proc.stdout.decode("utf-8"))


def query_overpass_landmarks() -> list[dict[str, Any]]:
    query = (
        '[out:json][timeout:45][bbox:33.82,-117.55,34.05,-117.25];'
        '(nwr["ref:US-CA:city_of_riverside_cultural_heritage_board"];);'
        'out center tags;'
    )
    last_err: Exception | None = None
    for endpoint in OVERPASS_ENDPOINTS:
        try:
            result = fetch_json(endpoint, form_data={"data": query}, timeout=55)
            elements = result.get("elements", [])
            if elements:
                return elements
        except Exception as exc:  # noqa: BLE001
            last_err = exc
            print(f"[sync_osm_landmarks] Overpass {endpoint} failed: {exc}", file=sys.stderr)
    raise RuntimeError(f"All Overpass endpoints failed: {last_err}")


def fetch_wikidata_entities(qids: list[str]) -> dict[str, dict[str, Any]]:
    unique = sorted({q for q in qids if q and q.startswith("Q")})
    if not unique:
        return {}
    entities: dict[str, dict[str, Any]] = {}
    for i in range(0, len(unique), 50):
        batch = unique[i : i + 50]
        params = urllib.parse.urlencode(
            {
                "action": "wbgetentities",
                "ids": "|".join(batch),
                "props": "labels|descriptions|claims|sitelinks",
                "languages": "en",
                "format": "json",
            }
        )
        data = fetch_json(f"{WIKIDATA_API}?{params}")
        entities.update(data.get("entities", {}))
    return entities


def commons_image_urls(filename: str) -> tuple[str, str]:
    clean = filename.strip().replace(" ", "_")
    md5 = hashlib.md5(clean.encode("utf-8")).hexdigest()
    quoted = urllib.parse.quote(clean)
    full = f"https://upload.wikimedia.org/wikipedia/commons/{md5[0]}/{md5[:2]}/{quoted}"
    thumb = f"https://upload.wikimedia.org/wikipedia/commons/thumb/{md5[0]}/{md5[:2]}/{quoted}/800px-{quoted}"
    return full, thumb


def parse_wd_time(time_str: str | None) -> tuple[str | None, int | None]:
    if not time_str:
        return None, None
    m = re.match(r"^[+-]?(\d{4})-(\d{2})-(\d{2})", time_str)
    if not m:
        return None, None
    year = int(m.group(1))
    month, day = int(m.group(2)), int(m.group(3))
    if month > 0 and day > 0:
        return f"{year:04d}-{month:02d}-{day:02d}", year
    return f"{year:04d}", year


def split_semicolon(raw: str | None) -> list[str]:
    if not raw:
        return []
    return [part.strip() for part in raw.split(";") if part.strip()]


def parse_year(raw: str | None) -> int | None:
    if not raw:
        return None
    m = re.search(r"(18\d{2}|19\d{2}|20\d{2})", raw)
    return int(m.group(1)) if m else None


def build_address(tags: dict[str, str], wd_entity: dict[str, Any] | None) -> str | None:
    parts = [
        tags.get("addr:housenumber", "").strip(),
        tags.get("addr:street", "").strip(),
        tags.get("addr:city", "").strip(),
        tags.get("addr:state", "").strip(),
        tags.get("addr:postcode", "").strip(),
    ]
    addr = " ".join(p for p in parts if p)
    if addr:
        return addr
    if wd_entity:
        for claim in wd_entity.get("claims", {}).get("P6375", []):
            val = claim.get("mainsnak", {}).get("datavalue", {}).get("value")
            if isinstance(val, dict) and val.get("text"):
                return val["text"].strip()
    return None


def main() -> int:
    existing: list[dict[str, Any]] = json.loads(LANDMARKS_PATH.read_text(encoding="utf-8"))
    existing_by_ref: dict[int, dict[str, Any]] = {}
    for lm in existing:
        rn = lm.get("refNumber")
        if isinstance(rn, int):
            existing_by_ref[rn] = lm

    osm_file_arg = None
    if len(sys.argv) >= 3 and sys.argv[1] == "--osm-file":
        osm_file_arg = Path(sys.argv[2])

    if osm_file_arg is not None:
        elements = json.loads(osm_file_arg.read_text(encoding="utf-8")).get("elements", [])
    else:
        elements = query_overpass_landmarks()

    # Group OSM elements by integer ref (preferring relation > way > node if duplicates)
    type_rank = {"relation": 3, "way": 2, "node": 1}
    osm_by_ref: dict[int, dict[str, Any]] = {}
    for el in elements:
        tags = el.get("tags") or {}
        raw_ref = str(tags.get("ref:US-CA:city_of_riverside_cultural_heritage_board", "")).strip()
        m = re.match(r"^(\d+)$", raw_ref)
        if not m:
            continue
        ref_num = int(m.group(1))
        prev = osm_by_ref.get(ref_num)
        if prev is None or type_rank.get(el.get("type", ""), 0) > type_rank.get(prev.get("type", ""), 0):
            osm_by_ref[ref_num] = el

    new_refs = sorted(ref for ref in osm_by_ref if ref not in existing_by_ref)
    if not new_refs:
        print(f"[sync_osm_landmarks] No new landmarks beyond existing {len(existing)} entries.")
        return 0

    print(f"[sync_osm_landmarks] Found {len(new_refs)} new landmark(s) in OSM: {new_refs}")

    # Fetch Wikidata entities for new landmarks
    new_qids = [
        (osm_by_ref[r].get("tags") or {}).get("wikidata", "").strip()
        for r in new_refs
    ]
    wd_entities = fetch_wikidata_entities(new_qids)

    # Also fetch labels for referenced architects, styles, and districts
    secondary_qids: list[str] = []
    for qid in new_qids:
        ent = wd_entities.get(qid)
        if not ent:
            continue
        claims = ent.get("claims", {})
        for prop in ("P84", "P149", "P361", "P193", "P631", "P287"):
            for c in claims.get(prop, []):
                val = c.get("mainsnak", {}).get("datavalue", {}).get("value")
                if isinstance(val, dict) and val.get("id"):
                    secondary_qids.append(val["id"])
    secondary_entities = fetch_wikidata_entities(secondary_qids)

    def wd_label(qid: str) -> str | None:
        ent = secondary_entities.get(qid) or wd_entities.get(qid)
        if not ent:
            return None
        return ent.get("labels", {}).get("en", {}).get("value")

    for ref_num in new_refs:
        el = osm_by_ref[ref_num]
        osm_type = el["type"]
        osm_id = el["id"]
        tags = el.get("tags") or {}
        center = el.get("center") or {}
        lat = el.get("lat", center.get("lat"))
        lon = el.get("lon", center.get("lon"))
        if lat is None or lon is None:
            print(f"[sync_osm_landmarks] Skipping #{ref_num}: missing coordinates", file=sys.stderr)
            continue

        qid = tags.get("wikidata", "").strip() or None
        wd = wd_entities.get(qid) if qid else None
        claims = wd.get("claims", {}) if wd else {}

        name = tags.get("name") or (wd.get("labels", {}).get("en", {}).get("value") if wd else None) or f"Landmark #{ref_num}"
        wd_desc = wd.get("descriptions", {}).get("en", {}).get("value") if wd else None

        # Start date / year
        start_date = tags.get("start_date")
        year = parse_year(start_date)
        if not start_date and "P571" in claims:
            t_val = claims["P571"][0].get("mainsnak", {}).get("datavalue", {}).get("value", {}).get("time")
            sd, yr = parse_wd_time(t_val)
            start_date = sd
            year = yr

        # Designation date & NHL status
        designation_date = None
        designation_year = None
        is_nhl = False
        nhl_date = None
        nhl_year = None
        for c in claims.get("P1435", []):
            target_id = c.get("mainsnak", {}).get("datavalue", {}).get("value", {}).get("id")
            quals = c.get("qualifiers", {})
            st_time = None
            if "P580" in quals:
                st_time = quals["P580"][0].get("datavalue", {}).get("value", {}).get("time")
            if target_id == RIVERSIDE_LANDMARK_DESIGNATION_QID:
                designation_date, designation_year = parse_wd_time(st_time)
            elif target_id == NHL_QID:
                is_nhl = True
                nhl_date, nhl_year = parse_wd_time(st_time)

        # Creators
        architects = split_semicolon(tags.get("architect"))
        if not architects:
            for c in claims.get("P84", []):
                cid = c.get("mainsnak", {}).get("datavalue", {}).get("value", {}).get("id")
                lbl = wd_label(cid) if cid else None
                if lbl and lbl not in architects:
                    architects.append(lbl)

        builders = split_semicolon(tags.get("builder"))
        designers = split_semicolon(tags.get("designer"))
        engineers = split_semicolon(tags.get("structural_engineer"))
        planners = split_semicolon(tags.get("planner"))

        # Architectural styles
        styles = split_semicolon(tags.get("building:architecture"))
        if not styles:
            for c in claims.get("P149", []):
                sid = c.get("mainsnak", {}).get("datavalue", {}).get("value", {}).get("id")
                if not sid:
                    continue
                mapped = STYLE_QID_TO_KEY.get(sid)
                if not mapped:
                    lbl = wd_label(sid)
                    if lbl:
                        mapped = re.sub(r"[^a-z0-9]+", "_", lbl.lower()).strip("_")
                if mapped and mapped not in styles:
                    styles.append(mapped)

        # Image from OSM wikimedia_commons or Wikidata P18
        commons_image = tags.get("wikimedia_commons")
        image_url = None
        thumbnail = None
        if not commons_image and "P18" in claims:
            p18_val = claims["P18"][0].get("mainsnak", {}).get("datavalue", {}).get("value")
            if isinstance(p18_val, str) and p18_val.strip():
                commons_image = f"File:{p18_val.strip()}"
        if commons_image:
            fname = commons_image.replace("File:", "", 1).strip()
            image_url, thumbnail = commons_image_urls(fname)

        # Wikipedia
        wikipedia = tags.get("wikipedia")
        wikipedia_url = None
        if wd and "enwiki" in wd.get("sitelinks", {}):
            title = wd["sitelinks"]["enwiki"].get("title")
            if title:
                wikipedia = wikipedia or f"en:{title}"
                wikipedia_url = "https://en.wikipedia.org/wiki/" + urllib.parse.quote(title.replace(" ", "_"))

        record = {
            "id": f"osm-{osm_type}-{osm_id}",
            "osmType": osm_type,
            "osmId": osm_id,
            "ref": str(ref_num),
            "refNumber": ref_num,
            "name": name,
            "historicName": name,
            "lat": lat,
            "lon": lon,
            "description": "",
            "wikidataDescription": wd_desc,
            "startDate": start_date,
            "year": year,
            "designationDate": designation_date,
            "designationYear": designation_year,
            "isNationalHistoricLandmark": is_nhl,
            "nationalHistoricLandmarkDate": nhl_date,
            "nationalHistoricLandmarkYear": nhl_year,
            "plaques": [],
            "hasPlaque": False,
            "architects": architects,
            "planners": planners,
            "planner": planners,
            "structuralEngineers": engineers,
            "structuralEngineer": engineers,
            "builders": builders,
            "builder": builders,
            "designers": designers,
            "designer": designers,
            "architectureStyles": styles,
            "historicDistricts": [],
            "historicDistrict": [],
            "notableResidents": [],
            "address": build_address(tags, wd),
            "wikidata": qid,
            "wikidataUrl": f"https://www.wikidata.org/wiki/{qid}" if qid else None,
            "wikipedia": wikipedia,
            "wikipediaUrl": wikipedia_url,
            "commonsImage": commons_image,
            "imageUrl": image_url,
            "thumbnail": thumbnail,
            "historicalImages": [],
            "historicalImage": None,
            "heritageWebsite": tags.get(
                "heritage:website",
                "https://riversideca.gov/cityclerk/boards-commissions/cultural-heritage-board",
            ),
            "osmUrl": f"https://www.openstreetmap.org/{osm_type}/{osm_id}",
            "natural": tags.get("natural"),
            "building": tags.get("building"),
            "historic": tags.get("historic"),
            "amenity": tags.get("amenity"),
            "openToPublic": False,
            "offersTours": False,
            "adaAccessible": False,
            "hasRestrooms": False,
            "website": tags.get("website"),
            "allTags": tags,
        }
        existing.append(record)
        print(f"  + Added Landmark #{ref_num}: {name} ({record['address']}, style={styles}, wd={qid})")

    existing.sort(key=lambda item: (item.get("refNumber") or 999999, item.get("name") or ""))
    LANDMARKS_PATH.write_text(json.dumps(existing, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[sync_osm_landmarks] Saved {len(existing)} landmarks to {LANDMARKS_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
