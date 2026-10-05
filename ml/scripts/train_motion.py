"""Train the moving-word (sequence) model on the BIM-SIGN Pose dataset.

Dataset: "BIM-SIGN Pose: Malaysian Sign Language Skeletal Pose Dataset",
N. Japar & M. T. Abdul Raki, Zenodo 2026, https://zenodo.org/records/21631884
License CC BY-NC 4.0 (non-commercial use, credit the authors).

Download keypoints_258.zip + metadata.zip into ml/data/raw/bimsign_pose/
and unzip them there, then:

    ml/.venv/bin/python ml/scripts/train_motion.py

Only the two hands are used (the app tracks hands, not the body). Each clip
becomes T frames of FEATURES values; see clip_features(). The Flutter app
MUST compute exactly the same features (lib/services/motion_features.dart),
which tests check against fixtures written by this script.

Outputs ml/models/word_motion/{model.tflite, labels.txt, report.json,
confusion.png} and test/fixtures/motion_features.json.
"""
import argparse
import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import tensorflow as tf
from sklearn.metrics import accuracy_score, classification_report, confusion_matrix

ML = Path(__file__).resolve().parents[1]
DATA = ML / "data" / "raw" / "bimsign_pose"
OUT = ML / "models" / "word_motion"
FIXTURES = ML.parent / "test" / "fixtures" / "motion_features.json"
SEED = 42

T = 32  # frames per sample after resampling
HAND = 63
FEATURES = 2 * (1 + HAND + 2)  # per hand: present flag, handshape, position


# ---------------------------------------------------------------------------
# Feature extraction. Keep in sync with lib/services/motion_features.dart.
# ---------------------------------------------------------------------------
def normalize_hands(pts, aspect):
    """(..., 21, 3) raw landmarks -> (..., 63) handshape and (...) hand size.
    Same steps as train.py normalize(): x and z times aspect, wrist at the
    origin, divide by the largest 2D distance from the wrist."""
    p = pts.astype(np.float32).copy()
    p[..., 0] *= aspect
    p[..., 2] *= aspect
    p -= p[..., :1, :]
    scale = np.linalg.norm(p[..., :2], axis=-1).max(-1)
    p /= np.where(scale > 0, scale, 1)[..., None, None]
    return p.reshape(*p.shape[:-2], HAND), scale


def clip_features(hands, aspect):
    """hands: (F, 2, 21, 3) raw landmarks of two hand tracks in [0, 1] image
    coordinates, all zeros where a hand is missing. aspect = width / height.

    1. Drop leading/trailing frames with no hand.
    2. The dominant hand is the track present in more frames
       (tie: the one whose wrist travels further).
    3. Resample to T frames by nearest index.
    4. Per frame, for the dominant then the other hand:
         present (0/1), handshape (63), position (2):
         dominant: wrist minus its mean wrist over the clip,
         other:    wrist minus the dominant wrist in the same frame,
       positions in units of the dominant hand's median size.
    Returns (T, FEATURES) float32, or None if no hand is ever seen.
    """
    hands = hands.astype(np.float32)
    present = np.abs(hands).reshape(len(hands), 2, -1).sum(-1) > 0  # (F, 2)
    any_hand = present.any(1)
    if not any_hand.any():
        return None
    first, last = np.argmax(any_hand), len(any_hand) - 1 - np.argmax(any_hand[::-1])
    hands, present = hands[first:last + 1], present[first:last + 1]

    wrist = hands[:, :, 0, :2].copy()  # (F, 2, 2)
    wrist[..., 0] *= aspect
    counts = present.sum(0)
    if counts[0] != counts[1]:
        dom = 0 if counts[0] > counts[1] else 1
    else:
        travel = [np.linalg.norm(np.diff(wrist[present[:, i], i], axis=0), axis=1).sum() for i in (0, 1)]
        dom = 0 if travel[0] >= travel[1] else 1
    order = [dom, 1 - dom]

    idx = np.round(np.linspace(0, len(hands) - 1, T)).astype(int)
    hands, present, wrist = hands[idx][:, order], present[idx][:, order], wrist[idx][:, order]

    shapes, sizes = normalize_hands(hands, aspect)  # (T, 2, 63), (T, 2)
    shapes[~present] = 0
    ref = float(np.median(sizes[present[:, 0], 0])) if present[:, 0].any() else 0.0
    if ref <= 0:
        ref = 1.0

    mean_dom = wrist[present[:, 0], 0].mean(0) if present[:, 0].any() else np.zeros(2, np.float32)
    pos = np.zeros((T, 2, 2), np.float32)
    pos[:, 0] = np.where(present[:, :1], wrist[:, 0] - mean_dom, 0)
    both = (present[:, 0] & present[:, 1])[:, None]
    pos[:, 1] = np.where(both, wrist[:, 1] - wrist[:, 0], 0)
    pos /= ref

    out = np.concatenate([present[..., None].astype(np.float32), shapes, pos], axis=-1)  # (T, 2, 66)
    return out.reshape(T, FEATURES)


# The dataset doesn't give video sizes. Pose landmarks show they share one
# shape: eye-to-mouth height / eye-to-eye width is ~1.7 in image units across
# clips (5-95%: 1.53-1.94), and real faces are ~1.0, so width/height ~1.7,
# i.e. 16:9 landscape video. Training jitters it, so being a bit off is fine.
DATASET_ASPECT = 16 / 9


def estimate_aspect(hands):
    return DATASET_ASPECT


# ---------------------------------------------------------------------------
# Dataset
# ---------------------------------------------------------------------------
def word_label(gloss):
    """'terima_kasih' -> 'TERIMA KASIH'; variants like 'baik_2' merge into 'BAIK'."""
    parts = gloss.split("_")
    if parts[-1].isdigit():
        parts = parts[:-1]
    return " ".join(parts).upper()


def load_sample(gloss, sample_id):
    """(F, 2, 21, 3): left and right hand tracks. Each keypoints_258 row is
    pose (33 x 4), left hand (21 x 3), right hand (21 x 3)."""
    a = np.load(DATA / "keypoints_258" / gloss / f"{sample_id}.npy").astype(np.float32)
    return np.stack([a[:, 132:195].reshape(-1, 21, 3), a[:, 195:258].reshape(-1, 21, 3)], axis=1)


def load_split(name):
    rows = pd.read_csv(DATA / "metadata" / "splits" / f"{name}.txt", sep="\t", header=None,
                       names=["id", "gloss", "gloss_id"])
    clips, glosses = [], []
    for r in rows.itertuples():
        path = DATA / "keypoints_258" / r.gloss / f"{r.id}.npy"
        if not path.exists():
            continue
        h = load_sample(r.gloss, r.id)
        if np.abs(h).sum() == 0:
            continue  # empty-pose clips (listed in the manifest's QC flags)
        clips.append(h)
        glosses.append(r.gloss)
    return clips, glosses


def augment(hands, rng):
    """Random temporal crop / speed, mirror (left-handed signers, mirrored
    cameras), small rotation, scale and jitter. hands: (F, 2, 21, 3)."""
    h = hands.copy()
    present = np.abs(h).reshape(len(h), 2, -1).sum(-1) > 0
    n = len(h)
    if n > 8:
        keep = rng.uniform(0.75, 1.0)
        length = max(4, int(n * keep))
        start = rng.integers(0, n - length + 1)
        h, present = h[start:start + length], present[start:start + length]
    # Drop a few frames (camera hiccups).
    if len(h) > 8:
        mask = rng.random(len(h)) > 0.1
        h, present = h[mask], present[mask]
    if rng.random() < 0.5:
        h[..., 0] = np.where(present[..., None], 1 - h[..., 0], 0)
    # Rotate / scale around the image centre, then jitter.
    a = np.deg2rad(rng.uniform(-12, 12))
    s = rng.uniform(0.85, 1.15)
    x, y = h[..., 0] - 0.5, h[..., 1] - 0.5
    rx, ry = (np.cos(a) * x - np.sin(a) * y) * s + 0.5, (np.sin(a) * x + np.cos(a) * y) * s + 0.5
    h[..., 0], h[..., 1] = rx, ry
    h[..., :2] += rng.normal(0, 0.003, h[..., :2].shape)
    h[~present] = 0
    return h


def build_model(n_classes):
    inp = tf.keras.layers.Input(shape=(T, FEATURES))
    x = inp
    for filters, k in [(128, 5), (128, 5)]:
        x = tf.keras.layers.Conv1D(filters, k, padding="same")(x)
        x = tf.keras.layers.BatchNormalization()(x)
        x = tf.keras.layers.ReLU()(x)
    x = tf.keras.layers.MaxPool1D(2)(x)
    for filters, k in [(192, 3), (192, 3)]:
        x = tf.keras.layers.Conv1D(filters, k, padding="same")(x)
        x = tf.keras.layers.BatchNormalization()(x)
        x = tf.keras.layers.ReLU()(x)
    x = tf.keras.layers.Concatenate()([tf.keras.layers.GlobalAveragePooling1D()(x), tf.keras.layers.GlobalMaxPooling1D()(x)])
    x = tf.keras.layers.Dropout(0.4)(x)
    x = tf.keras.layers.Dense(256, activation="relu")(x)
    x = tf.keras.layers.Dropout(0.4)(x)
    out = tf.keras.layers.Dense(n_classes, activation="softmax")(x)
    model = tf.keras.Model(inp, out)
    model.compile(optimizer=tf.keras.optimizers.Adam(1e-3), loss="sparse_categorical_crossentropy", metrics=["accuracy"])
    return model


_POOL_DATA = {}


def _init_pool(clips, aspects):
    _POOL_DATA["clips"], _POOL_DATA["aspects"] = clips, aspects


def _augmented(args):
    i, seed = args
    rng = np.random.default_rng(seed)
    aspect = _POOL_DATA["aspects"][i] * rng.uniform(0.85, 1.15)
    f = clip_features(augment(_POOL_DATA["clips"][i], rng), aspect)
    return f if f is not None else clip_features(_POOL_DATA["clips"][i], _POOL_DATA["aspects"][i])


def features_of(clips, aspects):
    return np.stack([clip_features(c, a) for c, a in zip(clips, aspects)])


def write_fixtures(clips, aspects, glosses):
    """A few clips with the expected features, for test/motion_features_test.dart."""
    rng = np.random.default_rng(SEED)
    # Clips with both hands somewhere in their first 60 frames.
    usable = [i for i, c in enumerate(clips) if (np.abs(c[:60]).reshape(len(c[:60]), 2, -1).sum(-1) > 0).any(0).all()]
    picks = rng.choice(usable, 6, replace=False)
    cases = []
    for k, i in enumerate(picks):
        h = clips[i][:60].copy()
        if k == 4:
            h[:, 1] = 0  # one hand only
        if k == 5:
            h[10:20] = 0  # a gap with no hands
        cases.append({
            "name": f"{glosses[i]}#{k}",
            "aspect": aspects[i],
            "frames": [[None if not np.abs(fr[j]).sum() else [round(float(v), 6) for v in fr[j].reshape(-1)]
                        for j in (0, 1)] for fr in h],
        })
        hh = np.array([[np.zeros(63) if c is None else c for c in fr] for fr in cases[-1]["frames"]],
                      np.float32).reshape(-1, 2, 21, 3)
        cases[-1]["expected"] = [round(float(v), 6) for v in clip_features(hh, aspects[i]).reshape(-1)]
    FIXTURES.parent.mkdir(parents=True, exist_ok=True)
    FIXTURES.write_text(json.dumps({"T": T, "features": FEATURES, "cases": cases}))
    print(f"wrote {FIXTURES.relative_to(ML.parent)}")


def main():
    from multiprocessing import Pool

    ap = argparse.ArgumentParser()
    ap.add_argument("--epochs", type=int, default=40)
    ap.add_argument("--copies", type=int, default=2, help="augmented copies of each training clip per epoch")
    args = ap.parse_args()
    tf.keras.utils.set_random_seed(SEED)

    import pickle

    cache = ML / "data" / "processed" / "bimsign_hands.pkl"
    if cache.exists():
        splits = pickle.loads(cache.read_bytes())
    else:
        print("loading clips ...")
        splits = {name: load_split(name) for name in ("train", "val", "test")}
        cache.parent.mkdir(parents=True, exist_ok=True)
        cache.write_bytes(pickle.dumps(splits))
    labels = sorted({word_label(g) for _, gs in splits.values() for g in gs})
    index = {l: i for i, l in enumerate(labels)}
    data = {}
    for name, (clips, glosses) in splits.items():
        aspects = [estimate_aspect(c) for c in clips]
        y = np.array([index[word_label(g)] for g in glosses])
        data[name] = (clips, aspects, y, glosses)
        print(f"{name}: {len(clips)} clips")
    print(f"{len(labels)} words (variants merged), median aspect {np.median(data['train'][1]):.2f}")

    write_fixtures(*[data["test"][k] for k in (0, 1, 3)])

    X_val = features_of(*data["val"][:2])
    X_test = features_of(*data["test"][:2])
    y_val, y_test = data["val"][2], data["test"][2]
    clips, aspects, y_tr, _ = data["train"]

    model = build_model(len(labels))
    best, best_weights = -1.0, None
    rng = np.random.default_rng(SEED)
    with Pool(initializer=_init_pool, initargs=(clips, aspects)) as pool:
        for epoch in range(args.epochs):
            # Fresh augmentation every epoch.
            jobs = [(i, int(rng.integers(1 << 31))) for i in range(len(clips)) for _ in range(args.copies)]
            X = np.stack(pool.map(_augmented, jobs, chunksize=256))
            y = np.repeat(y_tr, args.copies)
            lr = 1e-3 if epoch < args.epochs * 0.6 else 3e-4 if epoch < args.epochs * 0.85 else 1e-4
            model.optimizer.learning_rate.assign(lr)
            hist = model.fit(X, y, batch_size=128, epochs=1, shuffle=True, verbose=0,
                             validation_data=(X_val, y_val))
            val = hist.history["val_accuracy"][-1]
            print(f"epoch {epoch + 1:2d}/{args.epochs}  lr {lr:.0e}  "
                  f"train {hist.history['accuracy'][-1]:.3f}  val {val:.3f}", flush=True)
            if val > best:
                best, best_weights = val, model.get_weights()
    model.set_weights(best_weights)
    OUT.mkdir(parents=True, exist_ok=True)
    model.save_weights(ML / "data" / "processed" / "word_motion.weights.h5")

    probs = model.predict(X_test, verbose=0)
    pred = probs.argmax(1)
    top5 = np.mean([y in p for y, p in zip(y_test, np.argsort(-probs, 1)[:, :5])])
    acc = accuracy_score(y_test, pred)
    print(f"\nTEST: top-1 {acc:.3f}  top-5 {top5:.3f}  (best val {best:.3f})")
    report = classification_report(y_test, pred, labels=range(len(labels)), target_names=labels,
                                   output_dict=True, zero_division=0)
    worst = sorted(labels, key=lambda l: report[l]["f1-score"])[:10]
    print("hardest words:", ", ".join(f"{l} {report[l]['f1-score']:.2f}" for l in worst))

    # from_keras_model fails on BatchNormalization with this TF/Keras version
    # ("LLVM ERROR: Failed to infer result type(s)"); going through a
    # SavedModel works and gives the same outputs.
    import tempfile

    export_dir = tempfile.mkdtemp()
    model.export(export_dir)
    tflite = tf.lite.TFLiteConverter.from_saved_model(export_dir).convert()
    (OUT / "model.tflite").write_bytes(tflite)
    (OUT / "labels.txt").write_text("\n".join(labels) + "\n")

    # The exported model must agree with Keras.
    interp = tf.lite.Interpreter(model_content=tflite)
    inp, outp = interp.get_input_details()[0], interp.get_output_details()[0]
    interp.resize_tensor_input(inp["index"], [1, T, FEATURES])
    interp.allocate_tensors()
    agree = 0
    for i in range(200):
        interp.set_tensor(inp["index"], X_test[i:i + 1])
        interp.invoke()
        agree += interp.get_tensor(outp["index"]).argmax() == pred[i]
    print(f"tflite agrees with keras on {agree}/200 test clips; {len(tflite) / 1e6:.1f} MB")

    cm = confusion_matrix(y_test, pred, labels=range(len(labels)), normalize="true")
    plt.figure(figsize=(22, 20))
    plt.imshow(cm, cmap="Blues")
    plt.xticks(range(len(labels)), labels, rotation=90, fontsize=6)
    plt.yticks(range(len(labels)), labels, fontsize=6)
    plt.title(f"BIM-SIGN test set, top-1 {acc:.3f}")
    plt.tight_layout()
    plt.savefig(OUT / "confusion.png", dpi=110)

    (OUT / "report.json").write_text(json.dumps({
        "dataset": "BIM-SIGN Pose (Japar & Abdul Raki, Zenodo 2026, CC BY-NC 4.0) https://zenodo.org/records/21631884",
        "split": "dataset's stratified 80/10/10 split (seed 42); signers may appear in more than one split",
        "words": len(labels),
        "test_top1": acc,
        "test_top5": float(top5),
        "best_val": best,
        "per_word_f1": {l: report[l]["f1-score"] for l in labels},
    }, indent=1))
    print(f"saved {OUT.relative_to(ML.parent)}")


if __name__ == "__main__":
    import functools
    import builtins

    print = functools.partial(builtins.print, flush=True)  # noqa: A001 - see progress in logs
    main()
