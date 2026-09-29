"""Turn video labels from Label Studio into training samples.

In Label Studio: project → Export → JSON, save as ml/label_studio/export.json.

    ml/.venv/bin/python ml/scripts/labelstudio_to_samples.py [export.json]

For every labelled part of every video, takes --fps frames per second, finds
the hands with MediaPipe (same settings as extract_landmarks.py) and writes
ml/data/processed/video_samples.csv (same columns as landmarks.csv,
version = "video"). train.py adds it to the training data automatically.
"""
import argparse
import csv
import json
import urllib.parse
from collections import Counter
from pathlib import Path

import cv2
import mediapipe as mp
from mediapipe.tasks import python as mp_python
from mediapipe.tasks.python import vision
from tqdm import tqdm

from extract_landmarks import MAX_SIDE, MODEL, RAW, hand_columns

ML = Path(__file__).resolve().parents[1]
DEFAULT_EXPORT = ML / "label_studio" / "export.json"
OUT = ML / "data" / "processed" / "video_samples.csv"


def segments(task):
    """[(category, label, start_s, end_s)] from the task's latest annotation."""
    annotations = [a for a in task.get("annotations", []) if not a.get("was_cancelled")]
    if not annotations:
        return []
    fps = float(task["data"].get("fps") or 24)  # Label Studio's default frame rate
    out = []
    for r in annotations[-1]["result"]:
        if r.get("type") != "timelinelabels":
            continue
        category, label = r["value"]["timelinelabels"][0].split(":", 1)
        for rng in r["value"]["ranges"]:
            # Label Studio frames start at 1.
            out.append((category, label, (rng["start"] - 1) / fps, rng["end"] / fps))
    return out


def video_path(task):
    query = urllib.parse.urlparse(task["data"]["video"]).query
    return RAW / urllib.parse.parse_qs(query)["d"][0]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("export", nargs="?", type=Path, default=DEFAULT_EXPORT)
    ap.add_argument("--fps", type=float, default=10, help="samples per second of labelled video")
    args = ap.parse_args()

    detector = vision.HandLandmarker.create_from_options(
        vision.HandLandmarkerOptions(
            base_options=mp_python.BaseOptions(model_asset_path=str(MODEL)),
            running_mode=vision.RunningMode.IMAGE,
            num_hands=2,
            min_hand_detection_confidence=0.3,
        )
    )
    header = ["path", "version", "category", "label", "width", "height", "num_hands"]
    header += hand_columns(0) + hand_columns(1)
    empty_hand = [""] * len(hand_columns(0))

    tasks = json.loads(args.export.read_text())
    counts, missed = Counter(), 0
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with open(OUT, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(header)
        for task in tqdm(tasks, desc="videos"):
            segs = segments(task)
            if not segs:
                continue
            path = video_path(task)
            cap = cv2.VideoCapture(str(path))
            video_fps = cap.get(cv2.CAP_PROP_FPS)
            if not video_fps:
                print(f"skip (can't read): {path}")
                continue
            last = {}  # segment index -> time of last sample
            i = 0
            while True:
                ok, bgr = cap.read()
                if not ok:
                    break
                t = i / video_fps
                i += 1
                hit = next((k for k, s in enumerate(segs) if s[2] <= t <= s[3]), None)
                if hit is None or t - last.get(hit, -1e9) < 1 / args.fps - 1e-6:
                    continue
                last[hit] = t
                category, label = segs[hit][:2]

                h, w = bgr.shape[:2]
                scale = MAX_SIDE / max(h, w)
                if scale < 1:
                    bgr = cv2.resize(bgr, (round(w * scale), round(h * scale)), interpolation=cv2.INTER_AREA)
                rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
                result = detector.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb))

                hands = []
                for lms, handed in zip(result.hand_landmarks, result.handedness):
                    row = [handed[0].category_name, round(handed[0].score, 4)]
                    for p in lms:
                        row += [round(p.x, 5), round(p.y, 5), round(p.z, 5)]
                    hands.append(row)
                if not hands:
                    missed += 1
                while len(hands) < 2:
                    hands.append(empty_hand)
                rel = f"{path.relative_to(RAW).as_posix()}#t={t:.2f}"
                writer.writerow([rel, "video", category, label, w, h, len(result.hand_landmarks)] + hands[0] + hands[1])
                counts[f"{category}:{label}"] += 1
            cap.release()

    total = sum(counts.values())
    print(f"Saved {total} frames -> {OUT} (no hand detected in {missed})")
    for key, n in sorted(counts.items()):
        print(f"  {key}: {n}")


if __name__ == "__main__":
    main()
