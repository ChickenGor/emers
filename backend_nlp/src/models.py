"""
models.py
Modular model builders for emergency triage text classification baselines.
Includes TF-IDF + Logistic Regression and TF-IDF + Linear SVM pipelines.
Designed modularly to allow subsequent deep learning (e.g. XLM-RoBERTa) drop-ins.
"""

from typing import Optional
from sklearn.linear_model import LogisticRegression
from sklearn.svm import LinearSVC
from sklearn.pipeline import Pipeline
from .features import build_tfidf_feature_extractor


def build_logistic_regression_pipeline(
    feature_extractor=None,
    C: float = 1.0,
    max_iter: int = 1000,
    class_weight: str = "balanced",
    random_state: int = 42,
) -> Pipeline:
    """
    Constructs an end-to-end TF-IDF + Logistic Regression pipeline.
    """
    if feature_extractor is None:
        feature_extractor = build_tfidf_feature_extractor()

    clf = LogisticRegression(
        C=C,
        max_iter=max_iter,
        class_weight=class_weight,
        random_state=random_state,
        solver="lbfgs",
    )

    return Pipeline([
        ("features", feature_extractor),
        ("classifier", clf),
    ])


def build_linear_svm_pipeline(
    feature_extractor=None,
    C: float = 1.0,
    max_iter: int = 2000,
    class_weight: str = "balanced",
    random_state: int = 42,
) -> Pipeline:
    """
    Constructs an end-to-end TF-IDF + Linear SVM pipeline.
    """
    if feature_extractor is None:
        feature_extractor = build_tfidf_feature_extractor()

    clf = LinearSVC(
        C=C,
        max_iter=max_iter,
        class_weight=class_weight,
        random_state=random_state,
    )

    return Pipeline([
        ("features", feature_extractor),
        ("classifier", clf),
    ])


def get_model(model_name: str, **kwargs) -> Pipeline:
    """
    Factory function returning a configured pipeline by model name.
    """
    model_name_lower = model_name.lower()
    if "logreg" in model_name_lower or "logistic" in model_name_lower:
        return build_logistic_regression_pipeline(**kwargs)
    elif "svm" in model_name_lower or "svc" in model_name_lower:
        return build_linear_svm_pipeline(**kwargs)
    else:
        raise ValueError(
            f"Unknown model name '{model_name}'. Available baselines: 'logistic_regression', 'linear_svm'"
        )
