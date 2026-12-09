#!/usr/bin/env python3
"""
Queries Wikidata for the latest historic district assignments (P276 / P361 where
target entity has P31 = Q15243209 "historic district in the United States" or
matches a known Riverside Historic District) for all bundled landmarks and updates
RiversideLandmarks/Resources/landmarks.json + historic_districts.json.
"""
import json
import os
import subprocess
import urllib.parse

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANDMARKS_PATH = os.path.join(REPO_ROOT, "RiversideLandmarks", "Resources", "landmarks.json")
DISTRICTS_PATH = os.path.join(REPO_ROOT, "RiversideLandmarks", "Resources", "historic_districts.json")


def fetch_wd_entities(qids: list[str]) -> dict:
    entities = {}
    unique = sorted(set(q for q in qids if q and q.startswith("Q")))
    for i in range(0, len(unique), 50):
        batch = unique[i : i + 50]
        params = urllib.parse.urlencode({
            "action": "wbgetentities",
            "ids": "|".join(batch),
            "props": "labels|descriptions|claims",
            "languages": "en",
            "format": "json",
        })
        url = f"https://www.wikidata.org/w/api.php?{params}"
        out = subprocess.check_output(
            ["/usr/bin/curl", "-sfSL", "-A", "RiversideLandmarks-iOS/1.0 (https://oldriverside.org)", url],
            timeout=45,
        )
        data = json.loads(out.decode("utf-8"))
        entities.update(data.get("entities") or {})
    return entities


def claim_qids(entity: dict, prop: str) -> list[str]:
    out = []
    for stmt in (entity.get("claims") or {}).get(prop) or []:
        qid = (((stmt.get("mainsnak") or {}).get("datavalue") or {}).get("value") or {}).get("id")
        if isinstance(qid, str) and qid.startswith("Q"):
            out.append(qid)
    return out


def is_historic_district_entity(entity: dict) -> bool:
    p31 = set(claim_qids(entity, "P31"))
    # Q15243209 = historic district in the United States, Q15243208 = historic district, Q123705 = neighborhood
    if "Q15243209" in p31 or "Q15243208" in p31:
        return True
    label = ((entity.get("labels") or {}).get("en") or {}).get("value", "")
    if "historic district" in label.lower():
        return True
    return False


def main():
    with open(LANDMARKS_PATH, "r", encoding="utf-8") as f:
        landmarks = json.load(f)

    landmark_qids = [lm["wikidata"] for lm in landmarks if lm.get("wikidata")]
    print(f"Fetching Wikidata claims for {len(landmark_qids)} landmarks...")
    lm_entities = fetch_wd_entities(landmark_qids)

    candidate_qids = set()
    for ent in lm_entities.values():
        candidate_qids.update(claim_qids(ent, "P276"))
        candidate_qids.update(claim_qids(ent, "P361"))

    print(f"Fetching {len(candidate_qids)} referenced location/part-of entities...")
    ref_entities = fetch_wd_entities(list(candidate_qids))

    district_meta_by_name = {}
    if os.path.exists(DISTRICTS_PATH):
        with open(DISTRICTS_PATH, "r", encoding="utf-8") as f:
            for item in json.load(f):
                district_meta_by_name[item["name"]] = item

    assigned_counts = {}
    landmarks_with_districts = 0

    for lm in landmarks:
        qid = lm.get("wikidata")
        ent = lm_entities.get(qid) if qid else None
        if not ent:
            continue

        found_names = []
        seen = set()
        for prop in ("P276", "P361"):
            for target_qid in claim_qids(ent, prop):
                target_ent = ref_entities.get(target_qid)
                if not target_ent or not is_historic_district_entity(target_ent):
                    continue
                label = ((target_ent.get("labels") or {}).get("en") or {}).get("value", "").strip()
                if not label or label in seen:
                    continue
                seen.add(label)
                found_names.append(label)
                assigned_counts[label] = assigned_counts.get(label, 0) + 1

                existing = district_meta_by_name.get(label, {"name": label, "description": ""})
                existing["wikidataId"] = target_qid
                existing["wikidataUrl"] = f"https://www.wikidata.org/wiki/{target_qid}"
                district_meta_by_name[label] = existing

        lm["historicDistricts"] = found_names
        lm["historicDistrict"] = found_names
        if found_names:
            landmarks_with_districts += 1

    with open(LANDMARKS_PATH, "w", encoding="utf-8") as f:
        json.dump(landmarks, f, indent=2, ensure_ascii=False)
        f.write("\n")

    # Persist updated district metadata (preserving descriptions from Google Sheets)
    districts_list = sorted(district_meta_by_name.values(), key=lambda x: x["name"].lower())
    with open(DISTRICTS_PATH, "w", encoding="utf-8") as f:
        json.dump(districts_list, f, indent=2, ensure_ascii=False)
        f.write("\n")

    print(f"\nUpdated {landmarks_with_districts}/{len(landmarks)} landmarks with Wikidata historic districts:")
    for name, count in sorted(assigned_counts.items(), key=lambda kv: (-kv[1], kv[0])):
        wd = district_meta_by_name[name].get("wikidataId", "-")
        print(f"  {name} ({wd}): {count} landmarks")


if __name__ == "__main__":
    main()
