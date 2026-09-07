"""
train_baselines.py
Main pipeline script to train and benchmark TF-IDF + Logistic Regression
and TF-IDF + Linear SVM on the 2100-sample Multilingual Malaysian Emergency Dataset.
Strictly respects pre-assigned train/validation/test splits.
"""

import io
import os
import sys
import joblib
import pandas as pd
from tabulate import tabulate

# Ensure UTF-8 output across Windows environments
if sys.platform == "win32":
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

from src.data_loader import load_emergency_dataset, CLASSES
from src.models import build_logistic_regression_pipeline, build_linear_svm_pipeline
from src.evaluate import evaluate_model


def main():
    csv_path = "data/malaysia_emergency_slang_dataset_v2_2100_split.csv"
    results_dir = "results"
    os.makedirs(results_dir, exist_ok=True)

    print("\n" + "=" * 70)
    print(" [EMERS2] MULTILINGUAL EMERGENCY TRIAGE: BASELINE TRAINING PIPELINE")
    print("=" * 70)

    # 1. Load Dataset & Verify Split Partitioning
    print(f"\n[1/4] Loading dataset from: {csv_path}")
    dataset = load_emergency_dataset(csv_path)
    print(dataset.summary())

    # 2. Define Baselines
    models_to_train = {
        "TF-IDF + Logistic Regression": build_logistic_regression_pipeline(
            C=1.0, max_iter=1000, class_weight="balanced", random_state=42
        ),
        "TF-IDF + Linear SVM": build_linear_svm_pipeline(
            C=1.0, max_iter=2000, class_weight="balanced", random_state=42
        ),
    }

    comparison_rows = []

    # 3. Train & Evaluate
    print(f"\n[2/4] Training baseline models on {len(dataset.X_train)} training instances...")
    for model_name, pipeline in models_to_train.items():
        print(f"\n---> Training: {model_name}...")
        pipeline.fit(dataset.X_train, dataset.y_train)

        # Save serialized model pipeline
        model_slug = model_name.lower().replace(" ", "_").replace("+_", "").replace("+", "_")
        model_save_path = os.path.join(results_dir, f"{model_slug}_model.pkl")
        joblib.dump(pipeline, model_save_path)
        print(f"      Saved model artifact to: {model_save_path}")

        # Evaluate on Validation Split
        print(f"      Evaluating on Validation split (N={len(dataset.X_val)})...")
        val_report = evaluate_model(
            model=pipeline,
            X=dataset.X_val,
            y_true=dataset.y_val,
            class_names=CLASSES,
            model_name=model_name,
            split_name="validation",
            results_dir=results_dir,
            save_artifacts=True,
        )

        # Evaluate on Test Split (Primary Benchmark)
        print(f"      Evaluating on Test split (N={len(dataset.X_test)})...")
        test_report = evaluate_model(
            model=pipeline,
            X=dataset.X_test,
            y_true=dataset.y_test,
            class_names=CLASSES,
            model_name=model_name,
            split_name="test",
            results_dir=results_dir,
            save_artifacts=True,
        )

        test_report.print_summary()

        # Collect Comparison Stats
        for split_tag, r in [("Validation", val_report), ("Test", test_report)]:
            comparison_rows.append({
                "Model": model_name,
                "Split": split_tag,
                "Accuracy (%)": round(r.accuracy * 100, 2),
                "Macro Prec (%)": round(r.macro_precision * 100, 2),
                "Macro Rec (%)": round(r.macro_recall * 100, 2),
                "Macro F1 (%)": round(r.macro_f1 * 100, 2),
                "RED Recall (%)": round(r.per_class_recall["RED"] * 100, 2),
                "YELLOW Recall (%)": round(r.per_class_recall["YELLOW"] * 100, 2),
                "GREEN Recall (%)": round(r.per_class_recall["GREEN"] * 100, 2),
            })

    # 4. Save and Print Consolidated Comparison Table
    print(f"\n[3/4] Generating Consolidated Benchmark Comparison...")
    df_comparison = pd.DataFrame(comparison_rows)
    comparison_csv_path = os.path.join(results_dir, "baseline_comparison.csv")
    df_comparison.to_csv(comparison_csv_path, index=False)
    print(f"      Saved comparison table to: {comparison_csv_path}")

    # Generate Markdown Summary
    summary_md_path = os.path.join(results_dir, "baseline_summary.md")
    with open(summary_md_path, "w", encoding="utf-8") as f:
        f.write("# Baseline Benchmark Summary: Multilingual Emergency Triage\n\n")
        f.write(f"- **Dataset**: `{csv_path}` (2,100 samples)\n")
        f.write("- **Split**: Pre-defined split (Train: 1470, Val: 315, Test: 315) with zero reshuffling.\n")
        f.write("- **Target Classes**: `RED`, `YELLOW`, `GREEN` (Equally balanced 33.3% per class)\n\n")
        f.write("## Overall Comparison Table\n\n")
        f.write(df_comparison.to_markdown(index=False))
        f.write("\n\n## Key Observations\n")
        f.write("- **RED Recall Priority**: In medical triage, RED recall is the most vital clinical metric because a false negative on a life-threatening incident is catastrophic.\n")
        f.write("- Both TF-IDF + Logistic Regression and TF-IDF + Linear SVM establish strong classical baselines before advancing to multilingual transformer architectures (e.g. XLM-RoBERTa).\n")
    print(f"      Saved markdown summary to: {summary_md_path}")

    # Print Table to stdout
    print("\n" + "=" * 70)
    print(" [BENCHMARK] FINAL BASELINE BENCHMARK COMPARISON TABLE")
    print("=" * 70)
    print(df_comparison.to_string(index=False))
    print("=" * 70)
    print(f"\n[4/4] All results, confusion matrices, and metrics saved in: ./{results_dir}/\n")


if __name__ == "__main__":
    main()
