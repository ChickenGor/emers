# Baseline Benchmark Summary: Multilingual Emergency Triage

- **Dataset**: `data/malaysia_emergency_slang_dataset_v2_2100_split.csv` (2,100 samples)
- **Split**: Pre-defined split (Train: 1470, Val: 315, Test: 315) with zero reshuffling.
- **Target Classes**: `RED`, `YELLOW`, `GREEN` (Equally balanced 33.3% per class)

## Overall Comparison Table

| Model                        | Split      |   Accuracy (%) |   Macro Prec (%) |   Macro Rec (%) |   Macro F1 (%) |   RED Recall (%) |   YELLOW Recall (%) |   GREEN Recall (%) |
|:-----------------------------|:-----------|---------------:|-----------------:|----------------:|---------------:|-----------------:|--------------------:|-------------------:|
| TF-IDF + Logistic Regression | Validation |          94.92 |            94.99 |           94.92 |          94.94 |            95.24 |               95.24 |              94.29 |
| TF-IDF + Logistic Regression | Test       |          96.83 |            96.91 |           96.83 |          96.84 |            95.24 |               97.14 |              98.1  |
| TF-IDF + Linear SVM          | Validation |          95.24 |            95.32 |           95.24 |          95.25 |            95.24 |               96.19 |              94.29 |
| TF-IDF + Linear SVM          | Test       |          96.19 |            96.26 |           96.19 |          96.2  |            94.29 |               97.14 |              97.14 |

## Key Observations
- **RED Recall Priority**: In medical triage, RED recall is the most vital clinical metric because a false negative on a life-threatening incident is catastrophic.
- Both TF-IDF + Logistic Regression and TF-IDF + Linear SVM establish strong classical baselines before advancing to multilingual transformer architectures (e.g. XLM-RoBERTa).
