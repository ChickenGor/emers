"""
Multilingual Malaysian Emergency Slang & Contraction Normalizer
Author: FYP EMERS Team
Supports:
  - Bahasa Melayu (Standard, Pasar, SMS shortcuts)
  - English & Manglish (Colloquial Malaysian English)
  - Mandarin Chinese (Simplified & Traditional)
  - Cantonese (Spoken colloquial 廣東話 / 粵語)
  - Bahasa Rojak (Code-mixed BM + BI + Chinese dialects)
"""
import re
import sys

if sys.platform == "win32" and hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

class MalaysianSlangNormalizer:
    def __init__(self):
        # 1. SMS and common informal contractions (BM & Manglish)
        self.contractions = {
            r"\bxleh\b": "tak boleh",
            r"\btakleh\b": "tak boleh",
            r"\btak bole\b": "tak boleh",
            r"\bxde\b": "tak ada",
            r"\btakde\b": "tak ada",
            r"\bx\b": "tak",
            r"\btakda\b": "tak ada",
            r"\bskrg\b": "sekarang",
            r"\bskg\b": "sekarang",
            r"\bdkt\b": "dekat",
            r"\bkat\b": "dekat",
            r"\btgh\b": "tengah",
            r"\bbrp\b": "berapa",
            r"\bbpe\b": "berapa",
            r"\bjap\b": "sekejap",
            r"\bsiap\b": "selesai",
            r"\bknp\b": "kenapa",
            r"\bbkn\b": "bukan",
            r"\bdgn\b": "dengan",
            r"\butk\b": "untuk",
            r"\byg\b": "yang",
            r"\btlg\b": "tolong",
            r"\bpls\b": "tolong please",
            r"\bplz\b": "tolong please",
            r"\bplsss+\b": "tolong please",
            r"\bpape\b": "apa-apa",
            r"\bsape\b": "siapa",
            r"\bcamne\b": "macam mana",
            r"\bmcm mana\b": "macam mana",
            r"\bmcm\b": "macam",
            r"\bbile\b": "bila",
            r"\bkt\b": "dekat",
            r"\btengok\b": "lihat",
            r"\btgk\b": "lihat",
            r"\bdrpd\b": "daripada",
            r"\bdr\b": "dari",
            r"\bpown\b": "pun",
            r"\baje\b": "sahaja",
            r"\bje\b": "sahaja",
            r"\bjgk\b": "juga",
            r"\bjgak\b": "juga",
            r"\bkena\b": "terkena",
        }

        # 2. Multilingual Emergency Lexicon (BM, Manglish, Mandarin, Cantonese)
        self.emergency_lexicon = {
            # --- Bahasa Melayu & Pasar ---
            r"\brebah\b": "pengsan tidak sedar diri collapse",
            r"\btumbang\b": "jatuh pengsan collapse",
            r"\bpitam\b": "hilang kesedaran pening syncope",
            r"\bsemput\b": "sesak nafas asma dyspnea",
            r"\bx bernafas\b": "tidak bernafas henti nafas apnea",
            r"\btak nafas\b": "tidak bernafas henti nafas apnea",
            r"\bx nafas\b": "tidak bernafas henti nafas",
            r"\bxde nafas\b": "tidak bernafas henti nafas",
            r"\bx sedar\b": "tidak sedarkan diri tidak responsif unconscious",
            r"\btak sedar diri\b": "tidak sedarkan diri tidak responsif unconscious",
            r"\bx sedar diri\b": "tidak sedarkan diri unconscious",
            r"\btercekik\b": "saluran pernafasan tersumbat tercekik choking",
            r"\btersedak\b": "saluran pernafasan tersumbat choking",
            r"\beksiden\b": "kemalangan jalan raya trauma accident",
            r"\bterhantuk\b": "trauma hentakan kepala head trauma",
            r"\blebam\b": "hematoma lebam contusion",
            r"\bterkehel\b": "dislokasi sendi terkehel dislocation",
            r"\bterseliuh\b": "terseliuh sprain",
            r"\bpatah riuk\b": "fraktur tulang patah fracture",
            r"\bpatah\b": "fraktur tulang patah fracture",
            r"\bmelecur\b": "luka terbakar lecuran haba burn",
            r"\bmelepuh\b": "lepuh luka terbakar blister burn",
            r"\bterbakar\b": "luka terbakar burn",
            r"\bmemancut\b": "pendarahan arteri deras memancut severe bleeding",
            r"\bmembuak\b": "pendarahan deras banyak severe bleeding",
            r"\bdarah kuar\b": "pendarahan keluar bleeding",
            r"\bdarah banyak\b": "pendarahan teruk severe bleeding",
            r"\bberdarah x henti\b": "pendarahan berterusan tidak henti",
            r"\bterkoyak\b": "luka koyakan laserasi laceration",
            r"\bbisa\b": "racun bisa menyengat venom toxin",
            r"\bkena patuk\b": "gigitan ular berbisa snakebite",
            r"\bsengat tebuan\b": "sengatan tebuan anafilaksis wasp sting",
            r"\bracun\b": "keracunan toksin poisoning",
            r"\bkejang\b": "sawan kekejangan otot seizure convulsion",
            r"\bmember\b": "kawan rakan friend",
            r"\bgeng\b": "kawan rakan friend",
            r"\bgiler\b": "sangat teruk severe",
            r"\bgila wei\b": "sangat teruk severe",
            r"\baduhai\b": "",
            r"\baduh\b": "",
            r"\bsakit kepala\b": "sakit kepala headache",
            r"\bpening kepala\b": "pening kepala headache dizziness",
            r"\bpening\b": "pening dizziness",
            r"\bheadache\b": "headache sakit kepala",
            r"\bwei\b": "",
            r"\blah\b": "",
            r"\bsia\b": "",
            r"\bweh\b": "",

            # --- Manglish Colloquialisms ---
            r"\bfaint already\b": "pengsan tidak sedarkan diri unconscious",
            r"\bfainted la\b": "pengsan tidak sedarkan diri unconscious",
            r"\bfaint\b": "pengsan unconscious",
            r"\bcollapse\b": "rebah pengsan collapse unconscious",
            r"\bbleeding a lot\b": "pendarahan teruk severe bleeding",
            r"\bblood non stop\b": "pendarahan teruk severe bleeding",
            r"\bblood a lot\b": "pendarahan teruk severe bleeding",
            r"\bcannot breathe\b": "sesak nafas tidak bernafas dyspnea",
            r"\bchoking\b": "tercekik saluran nafas choking",
            r"\bheart attack\b": "serangan jantung sakit dada cardiac arrest",
            r"\bheart pain\b": "sakit dada cardiac chest pain",
            r"\bbroken bone\b": "patah tulang fracture",
            r"\bhot oil burn\b": "luka terbakar minyak scald burn",

            # --- Mandarin Chinese (Simplified & Traditional) ---
            r"晕倒": " pengsan unconscious 昏迷 ",
            r"暈倒": " pengsan unconscious 昏迷 ",
            r"不省人事": " tidak sedarkan diri unconscious 昏迷 ",
            r"昏迷不醒": " tidak sedarkan diri unconscious 昏迷 ",
            r"失去意识": " unconscious loss of consciousness ",
            r"没有呼吸": " tidak bernafas apnea no breathing ",
            r"無法呼吸": " sesak nafas cannot breathe dyspnea ",
            r"呼吸困难": " sesak nafas difficulty breathing dyspnea ",
            r"喘不过气": " sesak nafas difficulty breathing ",
            r"大出血": " pendarahan teruk massive bleeding hemorrhage ",
            r"流血不止": " pendarahan berterusan severe bleeding ",
            r"喷血": " pendarahan memancut spurting arterial blood ",
            r"心绞痛": " sakit dada chest pain cardiac arrest ",
            r"心脏病发": " serangan jantung heart attack cardiac arrest ",
            r"中风": " strok stroke facial droop ",
            r"窒息": " tercekik choking airway obstruction ",
            r"噎住": " tercekik choking ",
            r"骨折": " patah tulang fracture ",
            r"断骨": " patah tulang fracture ",
            r"烫伤": " melecur luka terbakar scald burn ",
            r"烧伤": " terbakar luka terbakar thermal burn ",
            r"抽搐": " sawan kejang convulsion seizure ",
            r"轻微擦伤": " luka calar minor abrasion ",
            r"头痛": " sakit kepala headache ",
            r"頭痛": " sakit kepala headache ",
            r"流鼻血": " hidung berdarah epistaxis nosebleed ",
            r"扭伤": " terseliuh sprain ",
            r"发烧": " demam panas fever pyrexia ",

            # --- Cantonese (Colloquial 廣東話 / 粵語) ---
            r"暈咗": " pengsan unconscious 昏迷 ",
            r"晕左": " pengsan unconscious 昏迷 ",
            r"唔識醒": " tidak sedarkan diri unconscious ",
            r"唔清醒": " tidak sedarkan diri unconscious ",
            r"心口好痛": " sakit dada chest pain cardiac arrest ",
            r"心口痛": " sakit dada chest pain ",
            r"吸唔到氣": " sesak nafas cannot breathe dyspnea ",
            r"冇得呼吸": " tidak bernafas apnea ",
            r"流好多血": " pendarahan teruk severe bleeding ",
            r"止唔到血": " pendarahan berterusan severe bleeding ",
            r"濁親": " tercekik choking airway obstruction ",
            r"哽親": " tercekik choking foreign body ",
            r"淥親": " melecur luka terbakar scald burn ",
            r"烫亲": " melecur luka terbakar scald burn ",
            r"斷手": " patah tangan arm fracture ",
            r"斷腳": " patah kaki leg fracture ",
            r"跌斷骨": " patah tulang fracture ",
            r"抽筋": " sawan kejang seizure cramp ",
            r"少少擦傷": " luka calar kecil minor scratch ",
            r"好小事": " minor non urgent ",
            r"跌親": " jatuh fall trauma ",
            r"撞親個頭": " trauma kepala head trauma ",
            r"發高燒": " demam panas high fever ",
        }

    def normalize(self, text: str) -> str:
        """
        Normalizes multilingual Malaysian emergency queries (BM, BI, Mandarin, Cantonese, Rojak).
        """
        if not text:
            return ""

        processed = text.strip()

        # Clean elongated repeated characters (e.g. tolooonggg -> tolong, gilaaa -> gila)
        processed = re.sub(r"(.)\1{2,}", r"\1\1", processed)

        # Expand SMS contractions (case-insensitive for Latin letters)
        for pattern, replacement in self.contractions.items():
            processed = re.sub(pattern, replacement, processed, flags=re.IGNORECASE)

        # Enhance with multilingual clinical emergency lexicon
        for pattern, replacement in self.emergency_lexicon.items():
            processed = re.sub(pattern, replacement, processed, flags=re.IGNORECASE)

        # Clean multiple spaces
        processed = re.sub(r"\s+", " ", processed).strip()

        return processed

if __name__ == "__main__":
    normalizer = MalaysianSlangNormalizer()
    samples = [
        # BM Pasar / SMS
        "member aku rebah tetiba kat mamak xleh nafas wei",
        # Manglish / Rojak
        "uncle heart pain suddenly pengsan cannot breathe la",
        # Mandarin
        "我朋友突然晕倒没有呼吸怎么办",
        # Cantonese
        "阿爸心口好痛暈咗唔識醒好驚呀",
        "淥親隻手起晒大水泡好痛",
        "bb濁親粒糖面色變藍吸唔到氣"
    ]
    print("Testing Multilingual Malaysian Emergency Normalizer:")
    print("=" * 65)
    for s in samples:
        print(f"Input : {s}")
        print(f"Output: {normalizer.normalize(s)}\n")
