"""
train_xlm_roberta.py
Main pipeline script to fine-tune XLM-RoBERTa on the 2100-sample Multilingual Emergency Dataset
and benchmark directly against the TF-IDF + Logistic Regression and TF-IDF + Linear SVM baselines.
"""

import io
import os
import sys
import pandas as pd

# Ensure UTF-8 output across Windows environments
if sys.platform == "win32":
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

from src.data_loader import load_emergency_dataset, CLASSES
from src.xlm_roberta import XLMRobertaTriagePipeline
from src.evaluate import evaluate_model


def main():
    csv_path = "data/malaysia_emergency_slang_dataset_v2_2100_split.csv"
    results_dir = "results"
    checkpoint_dir = os.path.join(results_dir, "xlm_roberta_checkpoint")
    os.makedirs(results_dir, exist_ok=True)

    print("\n" + "=" * 70)
    print(" [EMERS2] MULTILINGUAL EMERGENCY TRIAGE: XLM-RoBERTa DEEP LEARNING")
    print("=" * 70)

    # 1. Load Dataset & Verify Split
    print(f"\n[1/4] Loading dataset from: {csv_path}")
    dataset = load_emergency_dataset(csv_path)
    print(dataset.summary())

    # 2. Initialize XLM-RoBERTa Pipeline
    print(f"\n[2/4] Initializing XLM-RoBERTa ('xlm-roberta-base')...")
    xlm_pipeline = XLMRobertaTriagePipeline(
        model_name_or_path="xlm-roberta-base",
        num_labels=len(CLASSES),
        max_length=128,
    )

    # 3. Fine-Tune
    print(f"\n[3/4] Training XLM-RoBERTa on Train Split (1470 samples)...")
    xlm_pipeline.train(
        dataset_split=dataset,
        output_dir=checkpoint_dir,
        epochs=4,
        batch_size=16,
        learning_rate=2e-5,
        weight_decay=0.01,
    )

    # 4. Evaluate on Validation & Test Splits
    print(f"\n[4/4] Evaluating best XLM-RoBERTa model...")
    val_report = evaluate_model(
        model=xlm_pipeline,
        X=dataset.X_val,
        y_true=dataset.y_val,
        class_names=CLASSES,
        model_name="XLM-RoBERTa",
        split_name="validation",
        results_dir=results_dir,
        save_artifacts=True,
    )

    test_report = evaluate_model(
        model=xlm_pipeline,
        X=dataset.X_test,
        y_true=dataset.y_test,
        class_names=CLASSES,
        model_name="XLM-RoBERTa",
        split_name="test",
        results_dir=results_dir,
        save_artifacts=True,
    )

    test_report.print_summary()

    # 5. Build Consolidated 3-Way Benchmark Comparison
    baseline_csv = os.path.join(results_dir, "baseline_comparison.csv")
    if os.path.exists(baseline_csv):
        df_baselines = pd.read_csv(baseline_csv)
    else:
        df_baselines = pd.DataFrame()

    xlm_rows = [
        {
            "Model": "XLM-RoBERTa (Fine-Tuned)",
            "Split": "Validation",
            "Accuracy (%)": round(val_report.accuracy * 100, 2),
            "Macro Prec (%)": round(val_report.macro_precision * 100, 2),
            "Macro Rec (%)": round(val_report.macro_recall * 100, 2),
            "Macro F1 (%)": round(val_report.macro_f1 * 100, 2),
            "RED Recall (%)": round(val_report.per_class_recall["RED"] * 100, 2),
            "YELLOW Recall (%)": round(val_report.per_class_recall["YELLOW"] * 100, 2),
            "GREEN Recall (%)": round(val_report.per_class_recall["GREEN"] * 100, 2),
        },
        {
            "Model": "XLM-RoBERTa (Fine-Tuned)",
            "Split": "Test",
            "Accuracy (%)": round(test_report.accuracy * 100, 2),
            "Macro Prec (%)": round(test_report.macro_precision * 100, 2),
            "Macro Rec (%)": round(test_report.macro_recall * 100, 2),
            "Macro F1 (%)": round(test_report.macro_f1 * 100, 2),
            "RED Recall (%)": round(test_report.per_class_recall["RED"] * 100, 2),
            "YELLOW Recall (%)": round(test_report.per_class_recall["YELLOW"] * 100, 2),
            "GREEN Recall (%)": round(test_report.per_class_recall["GREEN"] * 100, 2),
        },
    ]

    df_overall = pd.concat([df_baselines, pd.DataFrame(xlm_rows)], ignore_index=True)
    overall_csv = os.path.join(results_dir, "overall_model_comparison.csv")
    df_overall.to_csv(overall_csv, index=False)

    overall_md = os.path.join(results_dir, "overall_model_comparison.md")
    with open(overall_md, "w", encoding="utf-8") as f:
        f.write("# Comprehensive Multilingual Emergency Triage Benchmark\n\n")
        f.write(f"- **Dataset**: `{csv_path}` (2,100 samples across 6 linguistic styles)\n")
        f.write("- **Split**: Fixed Train (1,470), Validation (315), Test (315) with zero reshuffling.\n")
        f.write("- **Classes**: `RED`, `YELLOW`, `GREEN` (Equally balanced 33.3% per class)\n\n")
        f.write("## 3-Way Model Comparison Table\n\n")
        f.write(df_overall.to_markdown(index=False))
        f.write("\n\n## Clinical Insights\n")
        f.write("- **RED Recall Significance**: Measures the critical ability of the emergency system to accurately trigger immediate life-saving response protocols without fatal false negatives.\n")

    print("\n" + "=" * 70)
    print(" [BENCHMARK] CONSOLIDATED 3-WAY MODEL BENCHMARK COMPARISON TABLE")
    print("=" * 70)
    print(df_overall.to_string(index=False))
    print("=" * 70)
    print(f"\nSaved overall comparison to: {overall_csv} and {overall_md}\n")


if __name__ == "__main__":
    main()
