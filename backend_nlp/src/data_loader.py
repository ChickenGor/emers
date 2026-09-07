"""
data_loader.py
Loads and validates the Malaysian Multilingual Emergency Triage Dataset.
Strictly respects the pre-existing train/validation/test split column.
"""

from dataclasses import dataclass
from typing import List, Tuple
import pandas as pd
import os

CLASSES: List[str] = ["RED", "YELLOW", "GREEN"]


@dataclass
class DatasetSplit:
    X_train: pd.Series
    y_train: pd.Series
    X_val: pd.Series
    y_val: pd.Series
    X_test: pd.Series
    y_test: pd.Series
    df_train: pd.DataFrame
    df_val: pd.DataFrame
    df_test: pd.DataFrame
    class_names: List[str]

    def summary(self) -> str:
        train_counts = self.y_train.value_counts()[self.class_names].to_dict()
        val_counts = self.y_val.value_counts()[self.class_names].to_dict()
        test_counts = self.y_test.value_counts()[self.class_names].to_dict()
        
        return (
            f"Dataset Summary:\n"
            f"  Train:      {len(self.X_train):>5} samples {train_counts}\n"
            f"  Validation: {len(self.X_val):>5} samples {val_counts}\n"
            f"  Test:       {len(self.X_test):>5} samples {test_counts}\n"
            f"  Total:      {len(self.X_train) + len(self.X_val) + len(self.X_test):>5} samples\n"
            f"  Target Classes: {self.class_names}"
        )


def load_emergency_dataset(csv_path: str = "data/malaysia_emergency_slang_dataset_v2_2100_split.csv") -> DatasetSplit:
    """
    Loads dataset from CSV, validates required columns, and partitions into
    train, validation, and test splits strictly according to the 'split' column.
    """
    if not os.path.exists(csv_path):
        raise FileNotFoundError(f"Dataset not found at {csv_path}. Please check file path.")

    df = pd.read_csv(csv_path)

    required_cols = {"text", "triage_level", "split"}
    missing_cols = required_cols - set(df.columns)
    if missing_cols:
        raise ValueError(f"Dataset missing required columns: {missing_cols}")

    # Verify target classes
    unique_classes = set(df["triage_level"].unique())
    expected_classes = set(CLASSES)
    if not unique_classes.issubset(expected_classes):
        raise ValueError(f"Unexpected triage levels: {unique_classes - expected_classes}")

    # Partitions strictly matching pre-existing split
    train_mask = df["split"] == "train"
    val_mask = df["split"] == "validation"
    test_mask = df["split"] == "test"

    df_train = df[train_mask].copy()
    df_val = df[val_mask].copy()
    df_test = df[test_mask].copy()

    if len(df_train) == 0 or len(df_val) == 0 or len(df_test) == 0:
        raise ValueError(
            f"Invalid split partitioning. Counts -> Train: {len(df_train)}, Val: {len(df_val)}, Test: {len(df_test)}"
        )

    return DatasetSplit(
        X_train=df_train["text"],
        y_train=df_train["triage_level"],
        X_val=df_val["text"],
        y_val=df_val["triage_level"],
        X_test=df_test["text"],
        y_test=df_test["triage_level"],
        df_train=df_train,
        df_val=df_val,
        df_test=df_test,
        class_names=CLASSES,
    )


if __name__ == "__main__":
    split = load_emergency_dataset()
    print(split.summary())
