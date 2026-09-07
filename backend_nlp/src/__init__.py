"""
src package initialization
"""
from .data_loader import load_emergency_dataset, DatasetSplit, CLASSES
from .features import build_tfidf_feature_extractor
from .models import build_logistic_regression_pipeline, build_linear_svm_pipeline, get_model
from .evaluate import evaluate_model, EvaluationReport

__all__ = [
    "load_emergency_dataset",
    "DatasetSplit",
    "CLASSES",
    "build_tfidf_feature_extractor",
    "build_logistic_regression_pipeline",
    "build_linear_svm_pipeline",
    "get_model",
    "evaluate_model",
    "EvaluationReport",
]
