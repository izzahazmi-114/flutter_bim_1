"""Extract MediaPipe hand landmarks from every image in the MSL dataset.

Output: ml/data/processed/landmarks.csv with one row per image:
    path, version, category, label, width, height, num_hands,
    h0_handedness, h0_score, h0_x0, h0_y0, h0_z0, ... h0_z20,
    h1_handedness, h1_score, h1_x0, ...                (empty if 1 hand)

Landmarks are stored raw (image-normalised x/y in [0,1], z relative to wrist)
so the normalisation can be changed in training without re-extracting.

Usage:
    ml/.venv/bin/python ml/scripts/extract_landmarks.py
"""
import csv
from pathlib import Path

import cv2
import mediapipe as mp
from mediapipe.tasks import python as mp_python
from mediapipe.tasks.python import vision
from tqdm import tqdm

ML = Path(__file__).resolve().parents[1]
RAW = ML / "data" / "raw"
OUT = ML / "data" / "processed" / "landmarks.csv"
MODEL = ML / "models" / "hand_landmarker.task"

# (version, category, folder) - folder contains one subfolder per class
SOURCES = [
    ("v1", "alphabet", RAW / "Dataset_MSL/Dataset_MSL/Alphabet_MSL"),
    ("v1", "number", RAW / "Dataset_MSL/Dataset_MSL/Number_MSL"),
    ("v1", "word", RAW / "Dataset_MSL/Dataset_MSL/SingleWord_MSL"),
    ("v2", "alphabet", RAW / "Dataset_MSL_Version 2/Dataset_MSL_Version 2/AlphabetsV2/AlphabetsV2"),
    ("v2", "number", RAW / "Dataset_MSL_Version 2/Dataset_MSL_Version 2/NumberV2/NumberV2"),
    ("v2", "word", RAW / "Dataset_MSL_Version 2/Dataset_MSL_Version 2/SingleWordsV2/SingleWordsV2"),
]
MAX_SIDE = 640  # downscale large V2 images for speed; detector resizes internally anyway


def hand_columns(i):
    cols = [f"h{i}_handedness", f"h{i}_score"]
    for j in range(21):
        cols += [f"h{i}_x{j}", f"h{i}_y{j}", f"h{i}_z{j}"]
    return cols


def main():
    detector = vision.HandLandmarker.create_from_options(
        vision.HandLandmarkerOptions(
            base_options=mp_python.BaseOptions(model_asset_path=str(MODEL)),
            running_mode=vision.RunningMode.IMAGE,
            num_hands=2,
            min_hand_detection_confidence=0.3,
        )
    )

    items = []
    for version, category, folder in SOURCES:
        for class_dir in sorted(p for p in folder.iterdir() if p.is_dir()):
            for img in sorted(class_dir.glob("*.jpg")):
                items.append((version, category, class_dir.name.upper(), img))

    header = ["path", "version", "category", "label", "width", "height", "num_hands"]
    header += hand_columns(0) + hand_columns(1)
    empty_hand = [""] * len(hand_columns(0))

    OUT.parent.mkdir(parents=True, exist_ok=True)
    missed = 0
    with open(OUT, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(header)
        for version, category, label, img in tqdm(items, desc="images"):
            bgr = cv2.imread(str(img))
            if bgr is None:
                continue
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

            rel = img.relative_to(RAW).as_posix()
            writer.writerow([rel, version, category, label, w, h, len(result.hand_landmarks)] + hands[0] + hands[1])

    print(f"Done: {len(items)} images, no hand detected in {missed} ({missed / len(items):.1%}). -> {OUT}")


if __name__ == "__main__":
    main()
