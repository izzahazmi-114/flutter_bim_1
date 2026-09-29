"""Prepare a Label Studio project for labelling sign videos.

Videos go in ml/data/raw/videos/ (subfolders are fine). One video can contain
many signs: in Label Studio you mark each part where a sign is held.

    ml/.venv/bin/python ml/scripts/label_studio_tasks.py [--add word:RUMAH ...]

Writes:
    ml/label_studio/labeling_config.xml   one label per sign ("category:LABEL"),
                                          from Supabase + any --add labels
    ml/label_studio/tasks.json            one task per video (path + frame rate)

Run it again after adding videos or signs, and import only the new tasks.
Then see labelstudio_to_samples.py for turning the labels into training data.
"""
import argparse
import json
import urllib.parse
from pathlib import Path
from xml.sax.saxutils import quoteattr

import cv2

from fetch_app_samples import request

ML = Path(__file__).resolve().parents[1]
RAW = ML / "data" / "raw"  # = LABEL_STUDIO_LOCAL_FILES_DOCUMENT_ROOT
VIDEOS = RAW / "videos"
OUT = ML / "label_studio"
VIDEO_TYPES = {".mp4", ".mov", ".webm", ".m4v"}
CATEGORIES = ["alphabet", "number", "word"]


def sign_labels(extra):
    # Published signs only (the anon key can't see drafts): use --add for those.
    rows = request("/rest/v1/signs?select=category,label,sort_order&order=sort_order.asc")
    labels = [f"{r['category']}:{r['label']}" for r in rows] + list(extra)
    labels = list(dict.fromkeys(labels))  # dedupe, keep order
    return sorted(labels, key=lambda l: CATEGORIES.index(l.split(":")[0]))


def labeling_config(labels):
    items = "\n".join(f"    <Label value={quoteattr(l)}/>" for l in labels)
    return f"""<View>
  <Header value="Select a label, then drag on the timeline over the part where that sign is held still."/>
  <Video name="video" value="$video" frameRate="$fps" timelineHeight="120"/>
  <TimelineLabels name="sign" toName="video">
{items}
  </TimelineLabels>
</View>
"""


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--add", nargs="*", default=[], help="extra labels, e.g. word:RUMAH")
    args = ap.parse_args()
    for l in args.add:
        if ":" not in l or l.split(":")[0] not in CATEGORIES:
            ap.error(f"--add {l!r}: use category:LABEL with category in {CATEGORIES}")

    OUT.mkdir(parents=True, exist_ok=True)
    labels = sign_labels(args.add)
    (OUT / "labeling_config.xml").write_text(labeling_config(labels))

    tasks = []
    for video in sorted(p for p in VIDEOS.rglob("*") if p.suffix.lower() in VIDEO_TYPES):
        cap = cv2.VideoCapture(str(video))
        fps = cap.get(cv2.CAP_PROP_FPS)
        cap.release()
        if not fps:
            print(f"skip (can't read): {video}")
            continue
        rel = video.relative_to(RAW).as_posix()
        tasks.append({"data": {
            "video": "/data/local-files/?d=" + urllib.parse.quote(rel),
            "fps": round(fps, 3),
        }})
    (OUT / "tasks.json").write_text(json.dumps(tasks, indent=2))
    print(f"{len(labels)} labels -> {OUT / 'labeling_config.xml'}")
    print(f"{len(tasks)} videos -> {OUT / 'tasks.json'}")


if __name__ == "__main__":
    main()
