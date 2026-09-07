"""
xlm_roberta.py
Modular XLM-RoBERTa fine-tuning and inference pipeline for Multilingual Emergency Triage.
"""

import os
import torch
import numpy as np
from typing import Dict, List, Tuple
from transformers import (
    AutoConfig,
    AutoModelForSequenceClassification,
    AutoTokenizer,
    Trainer,
    TrainingArguments,
)
from datasets import Dataset
from sklearn.metrics import accuracy_score, precision_score, recall_score, f1_score

from .data_loader import DatasetSplit, CLASSES


LABEL2ID = {label: i for i, label in enumerate(CLASSES)}
ID2LABEL = {i: label for i, label in enumerate(CLASSES)}


def compute_metrics_fn(eval_pred):
    predictions, labels = eval_pred
    preds = np.argmax(predictions, axis=1)
    acc = accuracy_score(labels, preds)
    macro_p = precision_score(labels, preds, average="macro", zero_division=0)
    macro_r = recall_score(labels, preds, average="macro", zero_division=0)
    macro_f1 = f1_score(labels, preds, average="macro", zero_division=0)
    return {
        "accuracy": acc,
        "macro_precision": macro_p,
        "macro_recall": macro_r,
        "macro_f1": macro_f1,
    }


class XLMRobertaTriagePipeline:
    """
    High-level wrapper around HuggingFace XLM-RoBERTa for Sequence Classification.
    """
    def __init__(
        self,
        model_name_or_path: str = "xlm-roberta-base",
        num_labels: int = 3,
        max_length: int = 128,
        device: str = None,
    ):
        self.model_name = model_name_or_path
        self.max_length = max_length
        self.device = device or ("cuda" if torch.cuda.is_available() else "cpu")

        self.tokenizer = AutoTokenizer.from_pretrained(model_name_or_path)
        self.config = AutoConfig.from_pretrained(
            model_name_or_path,
            num_labels=num_labels,
            id2label=ID2LABEL,
            label2id=LABEL2ID,
        )
        self.model = AutoModelForSequenceClassification.from_pretrained(
            model_name_or_path,
            config=self.config,
        ).to(self.device)

    def _prepare_dataset(self, texts: List[str], labels: List[str] = None) -> Dataset:
        data_dict = {"text": list(texts)}
        if labels is not None:
            data_dict["label"] = [LABEL2ID[lbl] for lbl in labels]

        ds = Dataset.from_dict(data_dict)

        def tokenize(batch):
            return self.tokenizer(
                batch["text"],
                padding="max_length",
                truncation=True,
                max_length=self.max_length,
            )

        return ds.map(tokenize, batched=True)

    def train(
        self,
        dataset_split: DatasetSplit,
        output_dir: str = "results/xlm_roberta_checkpoint",
        epochs: int = 4,
        batch_size: int = 16,
        learning_rate: float = 2e-5,
        weight_decay: float = 0.01,
        fp16: bool = None,
    ):
        """
        Fine-tunes XLM-RoBERTa using pre-split train and validation datasets.
        """
        if fp16 is None:
            fp16 = torch.cuda.is_available()

        train_ds = self._prepare_dataset(dataset_split.X_train, dataset_split.y_train)
        val_ds = self._prepare_dataset(dataset_split.X_val, dataset_split.y_val)

        training_args = TrainingArguments(
            output_dir=output_dir,
            eval_strategy="epoch",
            save_strategy="epoch",
            learning_rate=learning_rate,
            per_device_train_batch_size=batch_size,
            per_device_eval_batch_size=batch_size,
            num_train_epochs=epochs,
            weight_decay=weight_decay,
            load_best_model_at_end=True,
            metric_for_best_model="macro_f1",
            greater_is_better=True,
            fp16=fp16,
            logging_steps=25,
            save_total_limit=1,
            report_to="none",
            seed=42,
        )

        trainer = Trainer(
            model=self.model,
            args=training_args,
            train_dataset=train_ds,
            eval_dataset=val_ds,
            compute_metrics=compute_metrics_fn,
        )

        print(f"\n[XLM-RoBERTa] Commencing fine-tuning on {len(dataset_split.X_train)} samples...")
        print(f"               Device: {self.device.upper()} | FP16: {fp16} | Epochs: {epochs} | Batch Size: {batch_size}")
        train_result = trainer.train()

        # Save best model and tokenizer
        final_save_dir = os.path.join(output_dir, "best_model")
        self.model.save_pretrained(final_save_dir)
        self.tokenizer.save_pretrained(final_save_dir)
        print(f"[XLM-RoBERTa] Best fine-tuned model saved to: {final_save_dir}")

        return train_result

    def predict(self, texts) -> np.ndarray:
        """
        Scikit-learn compatible predict method returning string labels ('RED', 'YELLOW', 'GREEN').
        """
        self.model.eval()
        if hasattr(texts, "tolist"):
            texts = texts.tolist()
        elif not isinstance(texts, list):
            texts = list(texts)

        preds = []
        batch_size = 32

        with torch.no_grad():
            for i in range(0, len(texts), batch_size):
                batch_texts = texts[i : i + batch_size]
                inputs = self.tokenizer(
                    batch_texts,
                    padding=True,
                    truncation=True,
                    max_length=self.max_length,
                    return_tensors="pt",
                ).to(self.device)

                outputs = self.model(**inputs)
                batch_preds = torch.argmax(outputs.logits, dim=1).cpu().numpy()
                preds.extend([ID2LABEL[p] for p in batch_preds])

        return np.array(preds)
