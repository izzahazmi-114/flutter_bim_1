"""Check that the app's moving sign figures follow the original recordings.

For each exported word (assets/signs/motion/*.json), loads the original
30 fps BIM-SIGN Pose clip it came from ("source"), replays what the app draws
at every original frame — the exported frames, the app's gap filling
(SignMotion.fillHandGaps) and blending between frames (SignMotion.poseAt) —
and measures how far the drawn hand points are from the recorded ones.

Errors are in % of shoulder width (a hand is about 40-50 % wide), as the
median over a word's frames and its worst 5 %. Frames where the app filled a
lost hand are reported apart: those are educated guesses.

    ml/.venv/bin/python ml/scripts/check_motion_fidelity.py
    ml/.venv/bin/python ml/scripts/check_motion_fidelity.py --step 1   # as if exported at 30 fps
"""
import argparse
import json
from pathlib import Path

import numpy as np

from bimsign_motion_pictures import BODY, L_SHOULDER, MAX_FRAMES, OUT, R_SHOULDER, STEP, export, load
from train_motion import DATA, DATASET_ASPECT

WRISTS = {0: BODY.index(15), 1: BODY.index(16)}  # body wrist point per hand track (left, right)


def truth(pose, hands):
    """Original 30 fps hand tracks, trimmed and normalised exactly like export()."""
    present = np.abs(hands).reshape(len(hands), 2, -1).sum(-1) > 0
    any_hand = present.any(1)
    first = max(0, np.argmax(any_hand) - 4)
    last = min(len(any_hand), len(any_hand) - np.argmax(any_hand[::-1]) + 4)
    pose, hands, present = pose[first:last], hands[first:last], present[first:last]
    body = pose[:, BODY, :2].copy()
    body[..., 0] *= DATASET_ASPECT
    hxy = hands[..., :2].copy()
    hxy[..., 0] *= DATASET_ASPECT
    ls, rs = body[:, BODY.index(L_SHOULDER)], body[:, BODY.index(R_SHOULDER)]
    centre = np.median((ls + rs) / 2, axis=0)
    width = np.median(np.linalg.norm(ls - rs, axis=1))
    return (hxy - centre) / width, present


def frames_from(data):
    body = np.array(data["body"], float).reshape(len(data["body"]), -1, 2) / 100
    hands = [[None if h is None else np.array(h, float).reshape(-1, 2) / 100 for h in data[s]] for s in ("left", "right")]
    return body, hands


def fill(body, hands):
    """Python twin of SignMotion.fillHandGaps (lib/services/sign_motion.dart)."""
    out = []
    for side, track in enumerate(hands):
        seen = [i for i, h in enumerate(track) if h is not None]
        track = list(track)
        if seen:
            w = WRISTS[side]
            offset = {i: track[i][0] - body[i, w] for i in seen}
            for t, h in enumerate(track):
                if h is not None:
                    continue
                before = max((i for i in seen if i < t), default=None)
                after = min((i for i in seen if i > t), default=None)
                if before is None or after is None:
                    near = after if before is None else before
                    shape, off = hands[side][near] - hands[side][near][0], offset[near]
                else:
                    k = (t - before) / (after - before)
                    a, b = hands[side][before], hands[side][after]
                    shape = (a - a[0]) * (1 - k) + (b - b[0]) * k
                    off = offset[before] * (1 - k) + offset[after] * k
                track[t] = body[t, w] + off + shape
        out.append(track)
    return out


def pose_at(fps, hands, filled, seconds):
    """Python twin of SignMotion.poseAt for the hands. Also says if it was filled in."""
    f = min(max(seconds * fps, 0), len(filled[0]) - 1)
    i, k = int(f), f - int(f)
    result = []
    for side in (0, 1):
        a, b = filled[side][i], filled[side][min(i + 1, len(filled[side]) - 1)]
        was_filled = hands[side][i] is None or (k > 0 and hands[side][min(i + 1, len(hands[side]) - 1)] is None)
        if a is None or b is None:
            result.append((a if k < 0.5 else b, was_filled))
        else:
            result.append((a * (1 - k) + b * k, was_filled))
    return result


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--step", type=int, default=None, help="re-export with this frame step instead of reading the app's files")
    args = ap.parse_args()
    rows = []
    for path in sorted(OUT.glob("*.json")):
        data = json.loads(path.read_text())
        src = data.get("source")
        found = list((DATA / "keypoints_258").glob(f"*/{src}.npy")) if src is not None else []
        if not found:
            continue
        pose, hands_raw = load(found[0].parent.name, src)
        true_h, true_present = truth(pose, hands_raw)
        if args.step is not None:
            import bimsign_motion_pictures as bmp
            bmp.STEP, bmp.MAX_FRAMES = args.step, 10_000
            data = export(pose, hands_raw)
            data["fps"] = 30 // args.step
        body, hands = frames_from(data)
        filled = fill(body, hands)
        real_seconds = len(true_h) / 30
        app_seconds = len(body) / data["fps"]
        err, err_filled = [], []
        for t in range(len(true_h)):
            for side, (drawn, was_filled) in enumerate(pose_at(data["fps"], hands, filled, t / 30)):
                if not true_present[t, side] or drawn is None:
                    continue
                e = np.linalg.norm(drawn - true_h[t, side], axis=1).mean() * 100
                (err_filled if was_filled else err).append(e)
        rows.append((path.stem, np.median(err) if err else 0, np.percentile(err, 95) if err else 0,
                     np.median(err_filled) if err_filled else None, app_seconds / real_seconds))
    print(f"{'word':<18}{'median':>8}{'worst5%':>9}{'filled':>8}{'speed':>7}")
    for w, med, p95, filled_med, speed in sorted(rows, key=lambda r: -r[2])[:15]:
        print(f"{w:<18}{med:8.1f}{p95:9.1f}{'' if filled_med is None else f'{filled_med:8.1f}':>8}{speed:7.2f}")
    med = np.median([r[1] for r in rows])
    p95 = np.median([r[2] for r in rows])
    fl = [r[3] for r in rows if r[3] is not None]
    off = [r for r in rows if abs(r[4] - 1) > 0.05]
    print(f"\n{len(rows)} words · typical error {med:.1f}% of shoulder width (worst 5%: {p95:.1f}%)"
          f" · filled-in frames {np.median(fl):.1f}% in {len(fl)} words"
          f" · {len(off)} words play at the wrong speed: {', '.join(f'{r[0]} x{1 / r[4]:.2f}' for r in off) or 'none'}")


if __name__ == "__main__":
    main()
