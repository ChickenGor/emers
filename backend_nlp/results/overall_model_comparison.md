# Comprehensive Multilingual Emergency Triage Benchmark

- **Dataset**: `data/malaysia_emergency_slang_dataset_v2_2100_split.csv` (2,100 samples across 6 linguistic styles)
- **Split**: Fixed Train (1,470), Validation (315), Test (315) with zero reshuffling.
- **Classes**: `RED`, `YELLOW`, `GREEN` (Equally balanced 33.3% per class)

## 3-Way Model Comparison Table

| Model                        | Split      |   Accuracy (%) |   Macro Prec (%) |   Macro Rec (%) |   Macro F1 (%) |   RED Recall (%) |   YELLOW Recall (%) |   GREEN Recall (%) |
|:-----------------------------|:-----------|---------------:|-----------------:|----------------:|---------------:|-----------------:|--------------------:|-------------------:|
| TF-IDF + Logistic Regression | Validation |          94.92 |            94.99 |           94.92 |          94.94 |            95.24 |               95.24 |              94.29 |
| TF-IDF + Logistic Regression | Test       |          96.83 |            96.91 |           96.83 |          96.84 |            95.24 |               97.14 |              98.1  |
| TF-IDF + Linear SVM          | Validation |          95.24 |            95.32 |           95.24 |          95.25 |            95.24 |               96.19 |              94.29 |
| TF-IDF + Linear SVM          | Test       |          96.19 |            96.26 |           96.19 |          96.2  |            94.29 |               97.14 |              97.14 |
| XLM-RoBERTa (Fine-Tuned)     | Validation |          93.33 |            93.34 |           93.33 |          93.33 |            93.33 |               95.24 |              91.43 |
| XLM-RoBERTa (Fine-Tuned)     | Test       |          94.29 |            94.31 |           94.29 |          94.29 |            93.33 |               95.24 |              94.29 |

## Clinical Insights
- **RED Recall Significance**: Measures the critical ability of the emergency system to accurately trigger immediate life-saving response protocols without fatal false negatives.
