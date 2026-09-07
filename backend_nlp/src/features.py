"""
features.py
Feature extraction modules for multilingual emergency text classification.
Provides word-level and subword character-level TF-IDF representations.
"""

from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.pipeline import FeatureUnion


def build_tfidf_feature_extractor(
    word_ngram_range=(1, 2),
    char_ngram_range=(2, 5),
    min_df=2,
    sublinear_tf=True,
) -> FeatureUnion:
    """
    Constructs a multilingual-aware FeatureUnion combining:
    1. Word-level n-grams (captures lexical keywords across English, Malay, Chinese)
    2. Character within-word n-grams (captures Malaysian slang, typos, abbreviations e.g. 'xleh', 'skrg')
    """
    word_vectorizer = TfidfVectorizer(
        ngram_range=word_ngram_range,
        min_df=min_df,
        sublinear_tf=sublinear_tf,
        token_pattern=r"(?u)\b\w+\b",
    )

    char_vectorizer = TfidfVectorizer(
        ngram_range=char_ngram_range,
        min_df=min_df,
        sublinear_tf=sublinear_tf,
        analyzer="char_wb",
    )

    return FeatureUnion(
        transformer_list=[
            ("word_tfidf", word_vectorizer),
            ("char_tfidf", char_vectorizer),
        ]
    )
