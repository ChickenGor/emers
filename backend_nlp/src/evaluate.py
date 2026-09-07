"""
evaluate.py
Evaluation module for emergency triage classification.
Calculates Accuracy, Macro Precision/Recall/F1, Per-Class Recall,
Classification Report, and saves publication-quality Confusion Matrix plots.
"""

import json
import os
from dataclasses import asdict, dataclass
from typing import Any, Dict, List, Optional

import matplotlib.pyplot as plt
import numpy as np
import seaborn as sns
from sklearn.metrics import (
    accuracy_score,
    classification_report,
    confusion_matrix,
    f1_score,
    precision_score,
    recall_score,
)


@dataclass
class EvaluationReport:
    model_name: str
    split_name: str
    accuracy: float
    macro_precision: float
    macro_recall: float
    macro_f1: float
    weighted_f1: float
    per_class_recall: Dict[str, float]
    per_class_precision: Dict[str, float]
    per_class_f1: Dict[str, float]
    classification_report_str: str
    classification_report_dict: Dict[str, Any]
    confusion_matrix: List[List[int]]

    def print_summary(self):
        print(f"\n========================================================")
        print(f" EVALUATION REPORT: {self.model_name.upper()} ({self.split_name.upper()} SPLIT)")
        print(f"========================================================")
        print(f"  Accuracy:         {self.accuracy * 100:.2f}%")
        print(f"  Macro Precision:  {self.macro_precision * 100:.2f}%")
        print(f"  Macro Recall:     {self.macro_recall * 100:.2f}%")
        print(f"  Macro F1-Score:   {self.macro_f1 * 100:.2f}%")
        print(f"  Weighted F1:      {self.weighted_f1 * 100:.2f}%")
        print(f"\n--- PER-CLASS RECALL (Clinical Safety Benchmark) ---")
        for cls, rec in self.per_class_recall.items():
            flag = " [CRITICAL LIFE-SAVING]" if cls == "RED" else ""
            print(f"  {cls:>6} Recall: {rec * 100:>6.2f}%{flag}")
        print(f"\n--- FULL CLASSIFICATION REPORT ---")
        print(self.classification_report_str)


def plot_confusion_matrix(
    cm: np.ndarray,
    class_names: List[str],
    model_name: str,
    split_name: str,
    output_path: str,
):
    """
    Renders and saves a clean, publication-ready confusion matrix plot
    annotated with both sample counts and percentages.
    """
    cm_norm = cm.astype("float") / cm.sum(axis=1)[:, np.newaxis]

    annot = np.empty_like(cm).astype(str)
    for i in range(cm.shape[0]):
        for j in range(cm.shape[1]):
            count = cm[i, j]
            pct = cm_norm[i, j] * 100
            annot[i, j] = f"{count}\n({pct:.1f}%)"

    plt.figure(figsize=(7, 6), dpi=300)
    sns.set_theme(style="white")

    ax = sns.heatmap(
        cm,
        annot=annot,
        fmt="",
        cmap="Blues",
        xticklabels=class_names,
        yticklabels=class_names,
        cbar=True,
        linewidths=1.2,
        linecolor="white",
        square=True,
    )

    plt.title(
        f"Confusion Matrix: {model_name}\n({split_name.capitalize()} Split, N={cm.sum()})",
        fontsize=14,
        fontweight="bold",
        pad=16,
    )
    plt.xlabel("Predicted Triage Level", fontsize=12, fontweight="bold", labelpad=10)
    plt.ylabel("Ground Truth Triage Level", fontsize=12, fontweight="bold", labelpad=10)
    plt.tight_layout()

    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    plt.savefig(output_path, bbox_inches="tight")
    plt.close()


def evaluate_model(
    model,
    X,
    y_true,
    class_names: List[str],
    model_name: str = "baseline",
    split_name: str = "test",
    results_dir: str = "results",
    save_artifacts: bool = True,
) -> EvaluationReport:
    """
    Computes all standard triage metrics and saves confusion matrix and JSON report.
    """
    y_pred = model.predict(X)

    # Core scalar metrics
    acc = accuracy_score(y_true, y_pred)
    macro_p = precision_score(y_true, y_pred, labels=class_names, average="macro", zero_division=0)
    macro_r = recall_score(y_true, y_pred, labels=class_names, average="macro", zero_division=0)
    macro_f1 = f1_score(y_true, y_pred, labels=class_names, average="macro", zero_division=0)
    weighted_f1 = f1_score(y_true, y_pred, labels=class_names, average="weighted", zero_division=0)

    # Per-class metrics
    class_recalls = recall_score(y_true, y_pred, labels=class_names, average=None, zero_division=0)
    class_precisions = precision_score(y_true, y_pred, labels=class_names, average=None, zero_division=0)
    class_f1s = f1_score(y_true, y_pred, labels=class_names, average=None, zero_division=0)

    per_class_recall = {cls: float(r) for cls, r in zip(class_names, class_recalls)}
    per_class_precision = {cls: float(p) for cls, p in zip(class_names, class_precisions)}
    per_class_f1 = {cls: float(f) for cls, f in zip(class_names, class_f1s)}

    # Reports & Matrix
    report_dict = classification_report(y_true, y_pred, labels=class_names, output_dict=True, zero_division=0)
    report_str = classification_report(y_true, y_pred, labels=class_names, zero_division=0)
    cm = confusion_matrix(y_true, y_pred, labels=class_names)

    report = EvaluationReport(
        model_name=model_name,
        split_name=split_name,
        accuracy=float(acc),
        macro_precision=float(macro_p),
        macro_recall=float(macro_r),
        macro_f1=float(macro_f1),
        weighted_f1=float(weighted_f1),
        per_class_recall=per_class_recall,
        per_class_precision=per_class_precision,
        per_class_f1=per_class_f1,
        classification_report_str=report_str,
        classification_report_dict=report_dict,
        confusion_matrix=cm.tolist(),
    )

    if save_artifacts:
        os.makedirs(results_dir, exist_ok=True)
        # 1. Save Confusion Matrix Plot
        cm_filename = f"{model_name.lower().replace(' ', '_')}_{split_name}_confusion_matrix.png"
        cm_path = os.path.join(results_dir, cm_filename)
        plot_confusion_matrix(cm, class_names, model_name, split_name, cm_path)

        # 2. Save JSON metrics
        json_filename = f"{model_name.lower().replace(' ', '_')}_{split_name}_metrics.json"
        json_path = os.path.join(results_dir, json_filename)
        with open(json_path, "w", encoding="utf-8") as f:
            json.dump(
                {
                    "model_name": model_name,
                    "split_name": split_name,
                    "accuracy": report.accuracy,
                    "macro_precision": report.macro_precision,
                    "macro_recall": report.macro_recall,
                    "macro_f1": report.macro_f1,
                    "weighted_f1": report.weighted_f1,
                    "per_class_recall": report.per_class_recall,
                    "per_class_precision": report.per_class_precision,
                    "per_class_f1": report.per_class_f1,
                    "classification_report": report.classification_report_dict,
                    "confusion_matrix": report.confusion_matrix,
                },
                f,
                indent=2,
            )

    return report
