"""
Training and Evaluation Pipeline for Multilingual Malaysian Emergency Triage Classifier
Author: FYP EMERS Team
Supports: Bahasa Melayu, English, Mandarin Chinese, Cantonese, and Manglish / Rojak.
"""
import os
import sys
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
import joblib

if sys.platform == "win32" and hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

from sklearn.model_selection import train_test_split, StratifiedKFold, cross_val_score
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.pipeline import Pipeline, FeatureUnion
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report, confusion_matrix, accuracy_score, f1_score

from slang_normalizer import MalaysianSlangNormalizer

def run_training(dataset_path="malaysia_emergency_slang_dataset.csv", output_dir="."):
    print("=" * 65)
    print("EMERA AI: Multilingual Malaysian Emergency NLP & Triage Pipeline")
    print("=" * 65)

    # 1. Load Dataset
    if not os.path.exists(dataset_path):
        raise FileNotFoundError(f"Dataset not found at {dataset_path}")
    
    df = pd.read_csv(dataset_path, encoding="utf-8-sig")
    print(f"Loaded {len(df)} emergency samples across BM, English, Mandarin, & Cantonese.")
    print("\nClass distribution:")
    print(df["triage_level"].value_counts())

    # 2. Preprocess with Multilingual Malaysian Slang Normalizer
    normalizer = MalaysianSlangNormalizer()
    print("\nApplying Multilingual Slang & Contraction Normalization...")
    df["normalized_text"] = df["text"].apply(normalizer.normalize)

    X = df["normalized_text"]
    y = df["triage_level"]

    # 3. Stratified Train/Test Split (80/20)
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.20, random_state=42, stratify=y
    )
    print(f"Training set: {len(X_train)} samples | Test set: {len(X_test)} samples")

    # 4. Multilingual Hybrid Feature Union: Word (1-2) + Character-WB (2-4) n-grams
    # Character n-grams are critical for Chinese/Cantonese characters & Malay SMS shortcuts
    features = FeatureUnion([
        ("word_tfidf", TfidfVectorizer(
            ngram_range=(1, 2),
            analyzer="word",
            sublinear_tf=True,
            min_df=1
        )),
        ("char_tfidf", TfidfVectorizer(
            ngram_range=(2, 4),
            analyzer="char_wb",
            sublinear_tf=True,
            min_df=1
        ))
    ])

    pipeline = Pipeline([
        ("features", features),
        ("classifier", LogisticRegression(
            C=3.5,
            max_iter=1000,
            class_weight="balanced",
            random_state=42
        ))
    ])

    # 5. 5-Fold Stratified Cross-Validation
    print("\nRunning 5-Fold Stratified Cross-Validation...")
    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=42)
    cv_scores = cross_val_score(pipeline, X, y, cv=cv, scoring="f1_weighted")
    print(f"5-Fold CV Weighted F1-Score: {cv_scores.mean():.4f} (+/- {cv_scores.std():.4f})")

    # 6. Fit & Evaluate on Holdout Test Set
    pipeline.fit(X_train, y_train)
    y_pred = pipeline.predict(X_test)

    acc = accuracy_score(y_test, y_pred)
    f1_macro = f1_score(y_test, y_pred, average="macro")
    f1_weighted = f1_score(y_test, y_pred, average="weighted")

    print("\n" + "=" * 65)
    print("TEST EVALUATION RESULTS (BM, BI, Mandarin, Cantonese, Manglish):")
    print("=" * 65)
    print(f"Accuracy         : {acc * 100:.2f}%")
    print(f"Macro F1-Score   : {f1_macro:.4f}")
    print(f"Weighted F1-Score: {f1_weighted:.4f}\n")
    print("Detailed Classification Report:")
    labels = ["RED", "YELLOW", "GREEN"]
    print(classification_report(y_test, y_pred, target_names=labels))

    # 7. Generate and Save Confusion Matrix Plot for FYP Thesis
    cm = confusion_matrix(y_test, y_pred, labels=labels)
    plt.figure(figsize=(7, 6), dpi=300)
    sns.heatmap(
        cm, 
        annot=True, 
        fmt="d", 
        cmap="Blues", 
        xticklabels=[f"Pred: {l}" for l in labels],
        yticklabels=[f"True: {l}" for l in labels],
        cbar=True,
        annot_kws={"size": 14, "weight": "bold"}
    )
    plt.title("Multilingual Emergency NLP Triage Confusion Matrix\n(BM, English, Mandarin, Cantonese, Manglish)", fontsize=12, weight="bold", pad=15)
    plt.xlabel("Predicted Emergency Triage Level", fontsize=11, labelpad=10)
    plt.ylabel("Ground Truth Triage Level", fontsize=11, labelpad=10)
    plt.tight_layout()

    cm_path = os.path.join(output_dir, "triage_confusion_matrix.png")
    plt.savefig(cm_path)
    plt.close()
    print(f"Confusion Matrix Plot saved to: {cm_path}")

    # 8. Retrain Pipeline on full dataset for maximum real-time accuracy
    pipeline.fit(X, y)

    # 9. Save Serialized Model
    model_path = os.path.join(output_dir, "triage_model.pkl")
    joblib.dump(pipeline, model_path)
    print(f"Production Model saved to: {model_path}")
    print("=" * 65)
    print("Training Complete! Ready for Multilingual Inference.")
    print("=" * 65)

if __name__ == "__main__":
    run_training()
