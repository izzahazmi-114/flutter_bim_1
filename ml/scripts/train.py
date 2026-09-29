"""Train a landmark-based MSL classifier and export it to TFLite.

Evaluation protocol (honest, cross-signer):
    train on V1 (signer A)  ->  test on V2 (signer B, different room/camera)
Then the final model shipped to the app is retrained on V1 + V2, plus any
samples recorded in the app (app_samples.csv, from fetch_app_samples.py) and
labelled videos (video_samples.csv, from labelstudio_to_samples.py).

Usage:
    ml/.venv/bin/python ml/scripts/train.py --category alphabet   # alphabet | number | word | all
"""
import argparse
import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import seaborn as sns
import tensorflow as tf
from sklearn.metrics import accuracy_score, classification_report, confusion_matrix, precision_recall_fscore_support
from sklearn.model_selection import train_test_split

ML = Path(__file__).resolve().parents[1]
CSV = ML / "data" / "processed" / "landmarks.csv"
EXTRA_CSVS = [
    ML / "data" / "processed" / "app_samples.csv",    # from fetch_app_samples.py
    ML / "data" / "processed" / "video_samples.csv",  # from labelstudio_to_samples.py
]
OUT = ML / "models"
SEED = 42


# ---------------------------------------------------------------------------
# Feature normalisation. The Flutter app MUST implement exactly the same steps
# (see lib/services/landmark_normalizer.dart).
# ---------------------------------------------------------------------------
def normalize(pts: np.ndarray, width: float, height: float) -> np.ndarray:
    """pts: (21, 3) raw MediaPipe landmarks (x, y in [0,1], z) -> (63,) feature."""
    p = pts.astype(np.float32).copy()
    aspect = width / height
    p[:, 0] *= aspect          # make x and y the same unit
    p[:, 2] *= aspect          # MediaPipe z uses roughly the same scale as x
    p -= p[0]                  # wrist at origin
    scale = np.max(np.linalg.norm(p[:, :2], axis=1))
    if scale > 0:
        p /= scale             # hand size = 1
    return p.reshape(-1)


def hand_points(row, i):
    cols = [f"h{i}_{a}{j}" for j in range(21) for a in "xyz"]
    return row[cols].to_numpy(dtype=np.float32).reshape(21, 3)


def primary_hand(row):
    """Pick the larger hand (the signing hand is usually closest to the camera)."""
    best, best_area = None, -1.0
    for i in range(int(row["num_hands"])):
        pts = hand_points(row, i)
        area = np.ptp(pts[:, 0]) * np.ptp(pts[:, 1])
        if area > best_area:
            best, best_area = pts, area
    return best


def load(category):
    df = pd.read_csv(CSV)
    for extra in EXTRA_CSVS:
        if extra.exists():
            more = pd.read_csv(extra)
            print(f"+ {len(more)} samples from {extra.name}")
            df = pd.concat([df, more], ignore_index=True)
    if category != "all":
        df = df[df.category == category]
    n_all = len(df)
    df = df[df.num_hands > 0].reset_index(drop=True)
    print(f"{category}: {len(df)}/{n_all} images with a detected hand")
    X = np.stack([normalize(primary_hand(r), r.width, r.height) for _, r in df.iterrows()])
    return df, X


# ---------------------------------------------------------------------------
# Augmentation on landmarks
# ---------------------------------------------------------------------------
def augment(X, y, copies=4, rng=np.random.default_rng(SEED)):
    """Mirror (left-handed signers), rotate +-15 deg, scale, jitter."""
    pts = X.reshape(-1, 21, 3)
    out_X, out_y = [X], [y]
    mirrored = pts.copy()
    mirrored[:, :, 0] *= -1
    out_X.append(mirrored.reshape(len(X), -1))
    out_y.append(y)
    base = np.concatenate([pts, mirrored])
    base_y = np.concatenate([y, y])
    for _ in range(copies):
        a = np.deg2rad(rng.uniform(-15, 15, len(base)))
        c, s = np.cos(a), np.sin(a)
        p = base.copy()
        x0, y0 = p[:, :, 0].copy(), p[:, :, 1].copy()
        p[:, :, 0] = c[:, None] * x0 - s[:, None] * y0
        p[:, :, 1] = s[:, None] * x0 + c[:, None] * y0
        p *= rng.uniform(0.9, 1.1, (len(base), 1, 1))
        p += rng.normal(0, 0.02, p.shape)
        out_X.append(p.reshape(len(base), -1))
        out_y.append(base_y)
    return np.concatenate(out_X).astype(np.float32), np.concatenate(out_y)


def build_model(n_classes):
    model = tf.keras.Sequential([
        tf.keras.layers.Input(shape=(63,)),
        tf.keras.layers.Dense(128, activation="relu"),
        tf.keras.layers.Dropout(0.3),
        tf.keras.layers.Dense(64, activation="relu"),
        tf.keras.layers.Dropout(0.3),
        tf.keras.layers.Dense(n_classes, activation="softmax"),
    ])
    model.compile(optimizer="adam", loss="sparse_categorical_crossentropy", metrics=["accuracy"])
    return model


def fit(X, y, n_classes):
    X_tr, X_val, y_tr, y_val = train_test_split(X, y, test_size=0.15, stratify=y, random_state=SEED)
    X_tr, y_tr = augment(X_tr, y_tr)
    model = build_model(n_classes)
    model.fit(
        X_tr, y_tr, validation_data=(X_val, y_val), epochs=100, batch_size=64, verbose=0,
        callbacks=[tf.keras.callbacks.EarlyStopping(patience=10, restore_best_weights=True)],
    )
    return model


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--category", default="alphabet", choices=["alphabet", "number", "word", "all"])
    args = ap.parse_args()
    tf.keras.utils.set_random_seed(SEED)

    df, X = load(args.category)
    labels = sorted(df.label.unique(), key=lambda s: (not s.isdigit(), int(s) if s.isdigit() else 0, s))
    y = df.label.map({l: i for i, l in enumerate(labels)}).to_numpy()
    out_dir = OUT / args.category
    out_dir.mkdir(parents=True, exist_ok=True)

    # 1) Cross-signer evaluation: train V1 -> test V2 (app and video samples
    #    are only used for the final model below)
    tr, te = (df.version == "v1").to_numpy(), (df.version == "v2").to_numpy()
    model = fit(X[tr], y[tr], len(labels))
    pred = model.predict(X[te], verbose=0).argmax(1)
    acc = accuracy_score(y[te], pred)
    p, r, f1, _ = precision_recall_fscore_support(y[te], pred, average="macro", zero_division=0)
    print(f"\n=== {args.category}: train V1 -> test V2 (unseen signer) ===")
    print(f"accuracy {acc:.3f}  precision {p:.3f}  recall {r:.3f}  macro-F1 {f1:.3f}")
    print(classification_report(y[te], pred, labels=range(len(labels)), target_names=labels, zero_division=0))

    cm = confusion_matrix(y[te], pred, labels=range(len(labels)))
    size = max(6, len(labels) * 0.4)
    plt.figure(figsize=(size, size))
    sns.heatmap(cm, annot=len(labels) <= 15, fmt="d", xticklabels=labels, yticklabels=labels, cmap="Blues", cbar=False)
    plt.xlabel("Predicted"); plt.ylabel("True"); plt.title(f"{args.category}: V1 -> V2 (acc {acc:.2f})")
    plt.tight_layout(); plt.savefig(out_dir / "confusion_v1_to_v2.png", dpi=120); plt.close()

    # 2) Final model for the app: train on everything
    final = fit(X, y, len(labels))
    # Keras 3 + TF 2.16: from_keras_model() crashes, so go through a SavedModel
    saved = out_dir / "saved_model"
    final.export(str(saved))
    tflite = tf.lite.TFLiteConverter.from_saved_model(str(saved)).convert()
    (out_dir / "model.tflite").write_bytes(tflite)
    (out_dir / "labels.txt").write_text("\n".join(labels) + "\n")

    # sanity check: TFLite output == Keras output
    interp = tf.lite.Interpreter(model_content=tflite)
    interp.allocate_tensors()
    i_in, i_out = interp.get_input_details()[0]["index"], interp.get_output_details()[0]["index"]
    interp.set_tensor(i_in, X[:1])
    interp.invoke()
    assert np.allclose(interp.get_tensor(i_out), final.predict(X[:1], verbose=0), atol=1e-4)

    report = {
        "category": args.category, "classes": labels, "n_images_with_hand": int(len(df)),
        "cross_signer_v1_to_v2": {"accuracy": acc, "precision": p, "recall": r, "f1": f1},
        "tflite_bytes": len(tflite),
    }
    (out_dir / "report.json").write_text(json.dumps(report, indent=2))
    print(f"Saved {out_dir}/model.tflite ({len(tflite) / 1024:.0f} KB), labels.txt, report.json, confusion_v1_to_v2.png")


if __name__ == "__main__":
    main()
