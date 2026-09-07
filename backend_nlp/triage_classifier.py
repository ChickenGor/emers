"""
Multilingual Inference Module for Malaysian Emergency Triage Classification
Author: FYP EMERS Team
Supports: Bahasa Melayu, English, Mandarin Chinese, Cantonese, Manglish / Bahasa Rojak.
"""
import os
import sys
import joblib

if sys.platform == "win32" and hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

from slang_normalizer import MalaysianSlangNormalizer

class EmergencyTriageClassifier:
    def __init__(self, model_path="triage_model.pkl"):
        self.normalizer = MalaysianSlangNormalizer()
        
        # Resolve path
        if not os.path.isabs(model_path):
            base_dir = os.path.dirname(os.path.abspath(__file__))
            resolved_path = os.path.join(base_dir, model_path)
            if os.path.exists(resolved_path):
                model_path = resolved_path

        if not os.path.exists(model_path):
            raise FileNotFoundError(
                f"Triage model not found at {model_path}. Please run train_triage_classifier.py first."
            )

        self.model = joblib.load(model_path)
        self.classes = list(self.model.classes_)

    def predict(self, raw_query: str) -> dict:
        """
        Classifies an incoming query into a clinical triage category across BM, BI, Mandarin, or Cantonese.
        Returns:
            {
                "triage_level": "RED" | "YELLOW" | "GREEN",
                "confidence": float,
                "is_critical": bool,
                "normalized_query": str,
                "class_probabilities": dict
            }
        """
        if not raw_query or not raw_query.strip():
            return {
                "triage_level": "GREEN",
                "confidence": 1.0,
                "is_critical": False,
                "normalized_query": "",
                "class_probabilities": {"GREEN": 1.0, "YELLOW": 0.0, "RED": 0.0}
            }

        # 1. Multilingual Slang & Contraction Normalization
        normalized = self.normalizer.normalize(raw_query)

        # 2. Predict class & probabilities using subword/char n-gram model
        probs = self.model.predict_proba([normalized])[0]
        prob_dict = {cls_name: round(float(p), 4) for cls_name, p in zip(self.classes, probs)}

        pred_class = self.model.predict([normalized])[0]
        confidence = float(prob_dict[pred_class])

        # 3. Multilingual Clinical Safety Rule Override:
        # Life-threatening keywords in BM, BI, Mandarin, or Cantonese force RED triage
        # if the RED probability is at least 0.20
        critical_keywords = [
            # BM & Manglish
            "tidak bernafas", "tak bernafas", "henti nafas", "pengsan", 
            "tidak sedarkan diri", "rebah", "memancut", "tercekik",
            "serangan jantung", "racun", "kejang", "lemas", "putus",
            "unconscious", "collapse", "choking", "severe bleeding", "no pulse",
            # Mandarin
            "没有呼吸", "无法呼吸", "不省人事", "昏迷", "心绞痛", 
            "心脏病发", "大出血", "喷血", "窒息", "中风", "中毒", "溺水",
            # Cantonese
            "冇得呼吸", "吸唔到氣", "唔識醒", "唔清醒", "心口好痛", 
            "流好多血", "濁親", "哽親", "中風", "暈咗", "斷氣"
        ]
        
        lower_raw = raw_query.lower()
        if (any(kw in normalized for kw in critical_keywords) or any(kw in lower_raw for kw in critical_keywords)) and prob_dict.get("RED", 0) > 0.20:
            pred_class = "RED"
            confidence = max(confidence, prob_dict.get("RED", 0))

        is_critical = (pred_class == "RED")

        return {
            "triage_level": pred_class,
            "confidence": round(confidence, 4),
            "is_critical": is_critical,
            "normalized_query": normalized,
            "class_probabilities": prob_dict
        }

if __name__ == "__main__":
    classifier = EmergencyTriageClassifier()
    test_queries = [
        # Malay Pasar
        ("member aku rebah tetiba kat mamak xleh nafas wei", "BM Pasar"),
        # Manglish
        ("Uncle heart pain suddenly collapse at mamak cannot breathe la", "Manglish"),
        # Mandarin
        ("我朋友突然晕倒不省人事没有呼吸怎么办", "Mandarin"),
        ("整只手被滚汤烫伤起大水泡脱皮很痛", "Mandarin"),
        ("轻微擦伤有一点破皮没有流血", "Mandarin"),
        # Cantonese
        ("阿爸心口好痛暈咗唔識醒吸唔到氣好驚呀", "Cantonese"),
        ("隻手淥親熱湯起晒大水泡痛到死", "Cantonese"),
        ("打波輕微扭親手指有少少痛但郁到", "Cantonese"),
    ]
    print("Testing Multilingual Triage Classifier:")
    print("=" * 70)
    for q, lang in test_queries:
        res = classifier.predict(q)
        print(f"[{lang}] Query: {q}")
        print(f"Result: Level={res['triage_level']} (Conf: {res['confidence'] * 100:.1f}%) | Critical: {res['is_critical']}")
        print(f"Norm  : {res['normalized_query']}")
        print("-" * 70)
