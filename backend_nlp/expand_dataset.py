"""
Script to expand malaysia_emergency_slang_dataset.csv with Mandarin, Cantonese, and Manglish queries.
"""
import os
import pandas as pd

multilingual_samples = [
    # --- MANDARIN CHINESE (RED: Critical / Life-threatening) ---
    ("我朋友突然晕倒不省人事没有呼吸怎么办", "RED", "unconscious", "sudden collapse unconscious no breathing"),
    ("有人在轻快铁站突然胸痛倒地没有脉搏", "RED", "cardiac_arrest", "public cardiac arrest no pulse"),
    ("大出血喷血止不住快救命", "RED", "severe_hemorrhage", "severe arterial spurting hemorrhage"),
    ("吃花生突然脸肿呼吸困难喘不过气", "RED", "anaphylaxis", "peanut anaphylaxis airway edema"),
    ("小孩吃果冻噎住窒息脸色发紫", "RED", "choking", "choking on jelly cyanosis complete obstruction"),
    ("摩托车车祸头部撞击流血昏迷不醒", "RED", "head_trauma", "motorcycle trauma head injury unconscious"),
    ("老人突然中风半边脸歪不能说话", "RED", "stroke", "acute stroke facial droop aphasia"),
    ("工人触电倒地全身抽搐没有意识", "RED", "electrocution", "electric shock convulsion unconscious"),
    ("误喝漂白水洗洁精嘴巴吐白沫", "RED", "poisoning", "chemical ingestion foaming at mouth"),
    ("溺水刚救上岸没有心跳呼吸", "RED", "drowning", "submersion arrest pulseless"),
    ("胸口剧烈压迫感痛到左手臂冒冷汗", "RED", "cardiac_arrest", "acute myocardial infarction radiating pain"),
    ("被剧毒眼镜蛇咬伤腿部变黑呼吸急促", "RED", "snakebite", "venomous cobra bite systemic toxicity"),
    ("严重车祸乘客被夹住没有反应大出血", "RED", "severe_trauma", "severe vehicular entrapment hemorrhage unconscious"),
    ("婴儿呼吸停止嘴唇发黑发冷", "RED", "cardiac_arrest", "infant respiratory arrest cyanosis"),
    ("机器切断手指动脉流血如泉涌", "RED", "severe_hemorrhage", "traumatic amputation arterial bleeding"),

    # --- MANDARIN CHINESE (YELLOW: Urgent) ---
    ("开水烫伤整只手臂起大水泡脱皮很痛", "YELLOW", "burn", "severe scald burn blistering"),
    ("煮菜热油飞溅到脸上烫伤红肿", "YELLOW", "burn", "facial hot oil burn"),
    ("从楼梯摔下来腿骨折变形不敢动", "YELLOW", "fracture", "fall lower limb fracture deformity"),
    ("打篮球手指脱臼歪向一边剧痛", "YELLOW", "dislocation", "finger dislocation sports trauma"),
    ("切肉菜刀割伤手掌伤口很深流很多血", "YELLOW", "laceration", "deep palm knife laceration"),
    ("踩到生锈铁钉伤口很深需要打破伤风吗", "YELLOW", "puncture_wound", "rusty nail deep puncture tetanus"),
    ("哮喘发作呼吸急促喘鸣吸入器没效", "YELLOW", "asthma", "acute asthma refractory to inhaler"),
    ("被野狗咬伤小腿撕裂流血", "YELLOW", "animal_bite", "stray dog bite leg laceration"),
    ("小孩子发高烧39.8度全身发抖抽风", "YELLOW", "febrile_seizure", "pediatric hyperpyrexia febrile seizure"),
    ("吃海鲜肚子剧痛上吐下泻发冷脱水", "YELLOW", "food_poisoning", "acute gastroenteritis dehydration"),
    ("被黄蜂蛰了几只手臂红肿发烫剧痛", "YELLOW", "insect_sting", "multiple wasp stings localized pain"),
    ("脚踝严重扭伤肿得像网球不能着地", "YELLOW", "sprain", "severe ankle sprain massive edema"),
    ("羽毛球打中眼睛剧痛视力模糊有血丝", "YELLOW", "ocular_trauma", "blunt ocular trauma hyphema"),
    ("手指被铁门夹扁指甲发紫剧烈抽痛", "YELLOW", "trauma", "crush finger injury subungual hematoma"),
    ("流鼻血已经超过20分钟捏住鼻子还是止不住", "YELLOW", "epistaxis", "persistent severe epistaxis"),

    # --- MANDARIN CHINESE (GREEN: Stable / Inquiry) ---
    ("请问成人心肺复苏CPR每分钟要按压多少次", "GREEN", "first_aid_inquiry", "cpr compression rate inquiry"),
    ("被纸张割伤手指流了一点点血", "GREEN", "minor_cut", "paper cut minor bleeding"),
    ("新鞋磨脚后跟起了一个小水泡要刺破吗", "GREEN", "blister", "friction blister management"),
    ("膝盖擦伤有一点沙子要怎么清洗消毒", "GREEN", "abrasion", "road rash cleaning irrigation"),
    ("手臂被蚊子叮了很痒红肿可以擦什么药", "GREEN", "insect_bite", "mosquito bite antipruritic"),
    ("轻微头痛有一点发烧37.6度", "GREEN", "mild_fever", "low grade fever mild headache"),
    ("脚底有一根小木刺怎么拔出来", "GREEN", "foreign_body", "superficial splinter extraction"),
    ("马来西亚紧急救护车电话号码是多少", "GREEN", "first_aid_inquiry", "malaysia emergency hotline 999"),
    ("轻微扭伤可以用冰敷吗需要多久", "GREEN", "first_aid_inquiry", "cryotherapy ice timing inquiry"),
    ("被家里的猫轻轻抓破皮没有流血", "GREEN", "minor_scratch", "superficial domestic cat scratch"),
    ("大腿撞到桌角淤青了一小块", "GREEN", "bruise", "minor thigh contusion"),
    ("正常人安静时的心率是多少bpm", "GREEN", "first_aid_inquiry", "normal resting heart rate range"),
    ("喉咙有点痛吃了榴莲发热怎么缓解", "GREEN", "mild_symptom", "pharyngitis after durian"),
    ("跑步小腿抽筋应该怎么拉伸", "GREEN", "muscle_cramp", "calf cramp stretching technique"),
    ("急救箱里面基本要备有什么物品", "GREEN", "first_aid_inquiry", "first aid kit essential supplies"),

    # --- CANTONESE (RED: Critical / Life-threatening) ---
    ("我阿爸突然心口好痛暈咗唔識醒吸唔到氣", "RED", "cardiac_arrest", "acute myocardial infarction collapse unconscious"),
    ("bb濁親粒糖面色變晒藍色叫佢冇反應", "RED", "choking", "infant choking cyanotic unresponsive"),
    ("電梯壞咗夾到個頭成地都係血昏迷咗", "RED", "head_trauma", "severe crush head trauma massive hemorrhage"),
    ("游水沉咗落底救上嚟冇呼吸冇脈搏", "RED", "drowning", "drowning submersion arrest pulseless"),
    ("車禍撞車成身血卡住喺車入面唔識郁", "RED", "severe_trauma", "severe road accident trapped unresponsive"),
    ("大動脈噴血出嚟止唔到血快啲叫白車", "RED", "severe_hemorrhage", "arterial spurting bleeding ambulance urgent"),
    ("阿媽突然中風半邊身癱咗講唔到嘢口角歪", "RED", "stroke", "acute stroke hemiplegia facial droop"),
    ("食蝦突然喉嚨腫晒成個人窒息就快斷氣", "RED", "anaphylaxis", "severe shellfish anaphylaxis airway closure"),
    ("火燭成身燒傷黑晒皮肉甩出嚟好得人驚", "RED", "severe_burn", "extensive third degree burns shock"),
    ("食魚濁親魚骨卡住喉嚨吸唔到氣好辛苦", "RED", "choking", "foreign body airway obstruction acute distress"),
    ("俾癲狗咬到塊面撕裂噴血唔停", "RED", "animal_bite", "severe facial dog bite massive bleeding"),
    ("飲咗農藥殺蟲水口吐白沫成個人抽筋昏迷", "RED", "poisoning", "pesticide poisoning seizure unconscious"),

    # --- CANTONESE (YELLOW: Urgent) ---
    ("隻手淥親熱湯起晒大水泡紅晒痛到死", "YELLOW", "burn", "hot soup scald burn blistering"),
    ("煎魚啲油彈到塊面好痛起咗水泡", "YELLOW", "burn", "hot cooking oil facial burn"),
    ("踩單車跌親跌斷手骨條骨突咗出嚟少少", "YELLOW", "fracture", "bicycle fall open bone fracture"),
    ("打波跌親隻腳腫到豬蹄咁行唔到路", "YELLOW", "sprain", "severe sports ankle sprain edema"),
    ("跌樓梯膊頭甩臼移咗位郁唔到好痛", "YELLOW", "dislocation", "shoulder dislocation post-fall"),
    ("切菜唔小心把刀批入肉流好多血好深", "YELLOW", "laceration", "deep kitchen knife cut laceration"),
    ("踩到生鏽鐵釘插得好深會唔會破傷風", "YELLOW", "puncture_wound", "deep rusty nail puncture tetanus risk"),
    ("哮喘發作係咁咳喘鳴用咗藥都吸唔到氣", "YELLOW", "asthma", "acute asthma refractory"),
    ("俾野蜂針咗成隻手臂腫晒熱辣辣", "YELLOW", "insect_sting", "wasp sting localized severe edema"),
    ("細路發高燒39.5度成身震晒抽搐", "YELLOW", "febrile_seizure", "pediatric febrile seizure shaking"),
    ("食咗過期隔夜海鮮肚痛到抽筋嘔咗7次", "YELLOW", "food_poisoning", "severe acute food poisoning emesis"),
    ("俾玻璃碎插到手掌傷口好深血滴唔停", "YELLOW", "laceration", "glass shard deep palm wound"),
    ("流鼻血流咗15分鐘都止唔到捏住都流出嚟", "YELLOW", "epistaxis", "persistent nosebleed uncontrolled"),
    ("手指被車門夾扁指甲黑晒痛到出汗", "YELLOW", "trauma", "car door finger crush subungual"),
    ("眼角撞親角几成寸長傷口裂開流血", "YELLOW", "laceration", "periorbital laceration table corner"),

    # --- CANTONESE (GREEN: Stable / Inquiry) ---
    ("手指被張紙割親流咗一滴血貼咩好", "GREEN", "minor_cut", "minor paper cut advice"),
    ("著新波鞋刮親腳踭起咗個小水泡要點搞", "GREEN", "blister", "heel blister new shoes"),
    ("踩單車膝頭哥擦傷有少少沙點洗乾淨", "GREEN", "abrasion", "superficial knee scrape cleaning"),
    ("俾蚊咬到好痕紅咗一笪可以搽咩藥膏", "GREEN", "insect_bite", "mosquito bite antipruritic ointment"),
    ("有少少頭痛發熱37.5度要食藥嗎", "GREEN", "mild_fever", "low grade fever analgesic inquiry"),
    ("請問心肺復蘇CPR按壓同吹氣比例係幾多", "GREEN", "first_aid_inquiry", "cpr compression ratio 30 to 2"),
    ("手腕輕微扭親可以搽跌打酒定敷冰先", "GREEN", "first_aid_inquiry", "wrist sprain ice vs liniment"),
    ("大髀撞親床角有少少瘀青要敷幾耐冰", "GREEN", "bruise", "thigh bruise cold compression"),
    ("如果流鼻血應該仰頭定低頭撳住", "GREEN", "first_aid_inquiry", "epistaxis posture tilt forward"),
    ("指甲邊有倒刺扯親流咗少少血好小事", "GREEN", "minor_cut", "hangnail minor bleeding"),
    ("食多咗榴槤喉嚨痛有咩涼茶可以飲", "GREEN", "mild_symptom", "herbal tea pharyngitis"),
    ("屋企急救箱最緊要放咩藥", "GREEN", "first_aid_inquiry", "home first aid kit essentials"),

    # --- MANGLISH & BAHASA ROJAK (Code-mixed BM + BI + Chinese) ---
    ("Uncle suddenly chest pain and pengsan at mamak no pulse call 999", "RED", "cardiac_arrest", "acute collapse pulseless public"),
    ("My friend motor accident blood pouring out like fountain from leg", "RED", "severe_hemorrhage", "arterial hemorrhage motorcycle accident"),
    ("Baby choking on fish ball cannot breathe face turning dark purple wei", "RED", "choking", "choking foreign body cyanotic infant"),
    ("Ah Ma fell down from stairs head hit cement unconscious not waking up", "RED", "head_trauma", "elderly fall head trauma unconscious"),
    ("Severe asthma attack inhaler no use gasping for air dying already", "RED", "respiratory_arrest", "status asthmaticus acute failure"),
    ("Got stung by giant wasp suddenly throat tight swelling cannot swallow", "RED", "anaphylaxis", "wasp sting anaphylactic airway closure"),
    ("Friend got stabbed stomach bleeding non stop holding intestine", "RED", "severe_hemorrhage", "penetrating abdominal trauma massive bleed"),
    ("Aunty heart attack pain radiating to jaw sweating cold pale", "RED", "cardiac_arrest", "myocardial infarction acute signs"),

    # Manglish Yellow
    ("My hand scalded by boiling hot tom yam soup blister big big", "YELLOW", "burn", "scald burn boiling soup big blister"),
    ("Fell down playing football leg bone bent cannot step at all", "YELLOW", "fracture", "football limb fracture deformity"),
    ("Deep knife cut slicing beef bleeding a lot soaked 2 towels", "YELLOW", "laceration", "culinary knife laceration deep"),
    ("Shoulder popped out dislocated playing badminton cannot move arm", "YELLOW", "dislocation", "shoulder dislocation sports"),
    ("Dog bite stray dog leg torn bleeding need rabies vaccine or not", "YELLOW", "animal_bite", "stray dog bite laceration rabies"),
    ("Stepped on rusty nail in garden puncture very deep throbbing pain", "YELLOW", "puncture_wound", "deep rusty nail puncture tetanus"),
    ("Hot engine oil splashed on my forearm red and burning pain", "YELLOW", "burn", "hot engine oil contact burn"),
    ("Child having high fever 39.7C body shivering twitching slightly", "YELLOW", "febrile_seizure", "pediatric high pyrexia febrile seizure"),

    # Manglish Green
    ("Just a small paper cut finger bleeding a little bit only", "GREEN", "minor_cut", "minor paper cut"),
    ("New sports shoes friction blister on heel what plaster to put", "GREEN", "blister", "friction shoe blister"),
    ("Superficial knee graze falling down playground how to wash with Dettol", "GREEN", "abrasion", "playground scrape wound hygiene"),
    ("Mosquito bite itchy red bump on hand what cream to apply", "GREEN", "insect_bite", "mosquito bite pruritus cream"),
    ("Slight fever 37.7C after COVID vaccine can take Panadol or not", "GREEN", "mild_fever", "post-vaccine low pyrexia paracetamol"),
    ("How many times per minute compress chest for CPR ah", "GREEN", "first_aid_inquiry", "cpr compression frequency"),
    ("Sprained ankle slightly walking on uneven road no swelling", "GREEN", "mild_sprain", "minor sprain walking"),
    ("Small bruise on arm after bumping door frame how long to put ice", "GREEN", "bruise", "contusion ice application"),
    ("Where to find nearest AED station in KL area", "GREEN", "first_aid_inquiry", "nearest aed station inquiry"),
    ("Minor burn touching oven tray red only no blister safe or not", "GREEN", "burn", "first degree minor thermal burn")
]

# Read existing dataset
csv_path = "malaysia_emergency_slang_dataset.csv"
if os.path.exists(csv_path):
    df_existing = pd.read_csv(csv_path)
else:
    df_existing = pd.DataFrame(columns=["text", "triage_level", "category", "normalized_intent"])

df_new = pd.DataFrame(multilingual_samples, columns=["text", "triage_level", "category", "normalized_intent"])
df_combined = pd.concat([df_existing, df_new], ignore_index=True)
df_combined.drop_duplicates(subset=["text"], inplace=True)

df_combined.to_csv(csv_path, index=False, encoding="utf-8-sig")
print(f"Dataset successfully expanded! Total samples now: {len(df_combined)}")
print("\nClass Breakdown:")
print(df_combined["triage_level"].value_counts())
