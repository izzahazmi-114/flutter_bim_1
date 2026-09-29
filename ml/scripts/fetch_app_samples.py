"""Download hand-landmark samples recorded in the app (Profile → Admin →
Record samples) from Supabase into ml/data/processed/app_samples.csv.

The CSV has the same columns as landmarks.csv (version = "app"), and
train.py adds it to the training data automatically.

Logs in with an admin account (the samples table is admin-only), so no
secret keys are needed:
    ml/.venv/bin/python ml/scripts/fetch_app_samples.py
"""
import csv
import getpass
import json
import os
import re
import urllib.parse
import urllib.request
from pathlib import Path

ML = Path(__file__).resolve().parents[1]
OUT = ML / "data" / "processed" / "app_samples.csv"
CONFIG = ML.parent / "lib" / "config" / "supabase_config.dart"
PAGE = 1000  # Supabase's default max rows per request


def app_config(name):
    """Default value of a String.fromEnvironment in supabase_config.dart."""
    m = re.search(rf"'{name}',\s*defaultValue:\s*'([^']+)'", CONFIG.read_text())
    return m.group(1)


URL = os.environ.get("SUPABASE_URL") or app_config("SUPABASE_URL")
ANON_KEY = os.environ.get("SUPABASE_ANON_KEY") or app_config("SUPABASE_ANON_KEY")


def request(path, token=None, body=None):
    req = urllib.request.Request(
        URL + path,
        data=json.dumps(body).encode() if body is not None else None,
        headers={
            "apikey": ANON_KEY,
            "Authorization": f"Bearer {token or ANON_KEY}",
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(req) as r:
        return json.load(r)


def login():
    user = input("Admin username [adminbim]: ").strip() or "adminbim"
    email = user if "@" in user else f"{user}@bim.app"
    password = getpass.getpass("Password: ")
    return request("/auth/v1/token?grant_type=password", body={"email": email, "password": password})["access_token"]


def hand_columns(i):
    cols = [f"h{i}_handedness", f"h{i}_score"]
    for j in range(21):
        cols += [f"h{i}_x{j}", f"h{i}_y{j}", f"h{i}_z{j}"]
    return cols


def main():
    token = login()
    rows, offset = [], 0
    while True:
        query = urllib.parse.urlencode({"select": "*", "order": "id", "limit": PAGE, "offset": offset})
        page = request(f"/rest/v1/training_samples?{query}", token)
        rows += page
        if len(page) < PAGE:
            break
        offset += PAGE

    header = ["path", "version", "category", "label", "width", "height", "num_hands"]
    header += hand_columns(0) + hand_columns(1)
    empty_hand = [""] * len(hand_columns(0))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with open(OUT, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(header)
        for r in rows:
            hand = [r["handedness"] or "", r["score"] or 0] + r["landmarks"]
            path = f"app/{r['signer'] or 'unknown'}/{r['id']}"
            writer.writerow([path, "app", r["category"], r["label"], r["width"], r["height"], 1] + hand + empty_hand)

    counts = {}
    for r in rows:
        key = f"{r['category']}:{r['label']}"
        counts[key] = counts.get(key, 0) + 1
    print(f"Saved {len(rows)} samples -> {OUT}")
    for key, n in sorted(counts.items()):
        print(f"  {key}: {n}")


if __name__ == "__main__":
    main()
