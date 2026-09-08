class OfflineFirstAidService {
  static final OfflineFirstAidService _instance = OfflineFirstAidService._internal();
  factory OfflineFirstAidService() => _instance;
  OfflineFirstAidService._internal();

  final Map<String, String> _protocols = {
    'cpr': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: CPR]

If victim is unconscious and NOT breathing normally:
1. 📞 Call 999 immediately or shout for help to call 999.
2. 🫀 Chest Compressions: Place heels of hands in center of chest. Push hard and fast at 100-120 beats per minute (to rhythm of 'Baby Shark' or 'Stayin Alive').
3. 💨 30 Compressions : 2 Rescue Breathes (if trained). Otherwise, continuous CPR.
4. ⚡ Use an AED as soon as available.
""",
    'bleeding': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: SEVERE BLEEDING]

1. 🖐️ Direct Pressure: Press a clean cloth, bandage, or bare hand firmly directly over the wound.
2. ⬆️ Elevate: Keep the injured area elevated above the heart if no bone fracture is suspected.
3. 🩹 Firm Dressing: Wrap tightly with a bandage. DO NOT remove soaked bandages; add more layers on top.
4. 📞 Call 999 if bleeding does not stop after 10 minutes of continuous pressure.
""",
    'choking': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: CHOKING]

For ADULTS / CHILDREN over 1 year:
1. ✋ 5 Back Blows: Lean victim forward. Give 5 firm blows between shoulder blades with heel of hand.
2. ✊ 5 Abdominal Thrusts (Heimlich): Stand behind victim, wrap arms around waist. Place fist above navel, pull inward and upward quickly.
3. 🔄 Repeat 5 back blows & 5 abdominal thrusts until object is dislodged or person becomes unconscious.
4. 📞 If victim falls unconscious, start CPR immediately.
""",
    'burns': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: BURNS & SCALDS]

1. 💧 Cool Immediately: Hold burn under cool running tap water for AT LEAST 20 MINUTES.
2. ❌ DO NOT use ice, toothpaste, butter, or oil.
3. 🩹 Protect: Cover loosely with clean food cling wrap or a sterile non-stick bandage.
4. 🏥 Seek immediate medical attention if burn is larger than victim's palm, on face/hands, or blistering.
""",
    'fracture': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: FRACTURES & BONE INJURY]

1. 🛑 Immobilize: Do NOT try to straighten or push bone back in. Support injured limb in position found.
2. 🧊 Cold Pack: Apply ice wrapped in cloth for 15-20 mins to reduce swelling.
3. 🩹 Splint: Use rolled newspapers, cardboard, or stick secured with cloth to prevent movement.
4. 📞 Call 999 for severe pain, open bone wounds, or spine/neck injuries.
""",
    'snake': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: SNAKE BITES]

1. 🛑 Stay Calm & Still: Keep victim still to slow venom spread. Keep bitten limb below heart level.
2. ❌ DO NOT cut wound, suck venom, or apply tourniquet/ice.
3. 📸 Remember Snake Appearance: Note color/shape from safe distance if possible (do not catch it).
4. 📞 Transport immediately to nearest emergency department for antivenom.
""",
    'heatstroke': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: HEATSTROKE / HEAT EXHAUSTION]

1. 🏖️ Move to Shade: Bring person to cool, shaded, or air-conditioned area.
2. 🧊 Cool Down Rapidly: Apply cool wet cloths, spray water, or place ice packs under armpits and neck.
3. 🥤 Hydrate: Give small sips of cool water ONLY if fully conscious.
4. 📞 Call 999 if confused, hot dry skin, or fainting.
""",
    'drowning': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: DROWNING / WATER RESCUE]

1. 🌊 Safe Retrieval: Remove victim from water without endangering yourself.
2. 👂 Check Breathing: Look, listen, feel for 10 seconds.
3. 💨 Rescue Breathes First: Give 5 initial rescue breaths.
4. 🫀 Start CPR: 30 chest compressions : 2 rescue breaths. Continue until emergency personnel arrive.
""",
    'stroke': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: STROKE (F.A.S.T.)]

Perform F.A.S.T. Assessment:
• 😃 F - Face Drooping: Ask victim to smile. Is one side drooping?
• 🖐️ A - Arm Weakness: Ask victim to raise both arms. Does one arm drift downward?
• 🗣️ S - Speech Difficulty: Ask victim to repeat a simple sentence. Is speech slurred?
• ⏰ T - Time to Call 999: Call emergency immediately if ANY sign is present!
""",
    'seizure': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: SEIZURES / EPILEPSY]

1. 🛡️ Protect: Clear hard or sharp objects away from victim. Place folded cloth under head.
2. ❌ DO NOT hold victim down or force anything into their mouth.
3. ⏱️ Time It: Note seizure duration. Turn victim onto side (recovery position) once jerking stops.
4. 📞 Call 999 if seizure lasts > 5 minutes or victim is pregnant/injured.
""",
    'chestpain': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: CHEST PAIN / HEART ATTACK]

1. 🪑 Rest Immediately: Have person sit down on floor in semi-seated position, leaning back.
2. 📞 Call 999 Immediately.
3. 💊 Medication: If prescribed GTN spray/tablets or non-allergic aspirin, assist them to take it.
4. 🫀 Be Ready for CPR: If victim loses consciousness and stops breathing, begin CPR instantly.
""",
    'poison': """
⚠️ [OFFLINE EMERGENCY FIRST-AID: POISONING / TOXIC INGESTION]

1. ❌ DO NOT induce vomiting unless instructed by medical professionals.
2. 🧪 Identify Container: Keep chemical label or poison container for emergency personnel.
3. 💧 Skin/Eye Contact: Flush affected area with clean running water for 15-20 minutes.
4. 📞 Call 999 or National Poison Centre immediately.
"""
  };

  /// Match user prompt to offline protocol
  String getOfflineResponse(String query) {
    final lower = query.toLowerCase();

    if (lower.contains('cpr') || lower.contains('heart stop') || lower.contains('not breathing') || lower.contains('pengsan') || lower.contains('tak bernafas')) {
      return _protocols['cpr']!;
    }
    if (lower.contains('bleed') || lower.contains('darah') || lower.contains('wound') || lower.contains('luka')) {
      return _protocols['bleeding']!;
    }
    if (lower.contains('chok') || lower.contains('tercekik') || lower.contains('airway')) {
      return _protocols['choking']!;
    }
    if (lower.contains('burn') || lower.contains('scald') || lower.contains('melecur') || lower.contains('terbakar')) {
      return _protocols['burns']!;
    }
    if (lower.contains('fracture') || lower.contains('patah') || lower.contains('bone') || lower.contains('tulang')) {
      return _protocols['fracture']!;
    }
    if (lower.contains('snake') || lower.contains('ular') || lower.contains('bite') || lower.contains('patuk')) {
      return _protocols['snake']!;
    }
    if (lower.contains('stroke') || lower.contains('angin ahmar') || lower.contains('slurred') || lower.contains('droop')) {
      return _protocols['stroke']!;
    }
    if (lower.contains('heat') || lower.contains('strok haba') || lower.contains('sunstroke')) {
      return _protocols['heatstroke']!;
    }
    if (lower.contains('drown') || lower.contains('lemas') || lower.contains('water')) {
      return _protocols['drowning']!;
    }
    if (lower.contains('seizure') || lower.contains('fit') || lower.contains('sawan') || lower.contains('convulsion')) {
      return _protocols['seizure']!;
    }
    if (lower.contains('chest pain') || lower.contains('sakit dada') || lower.contains('heart attack')) {
      return _protocols['chestpain']!;
    }
    if (lower.contains('poison') || lower.contains('racun') || lower.contains('chemical') || lower.contains('ingest')) {
      return _protocols['poison']!;
    }

    // Default general emergency response
    return """
⚠️ [EMERA OFFLINE FIRST-AID ASSISTANT]

I am currently running in Offline Mode. 

For Immediate Emergency Steps:
• 📞 Call 999 immediately if victim is unresponsive, bleeding severely, or struggling to breathe.
• 🫀 CPR: Press center of chest hard and fast (100-120 bpm).
• 🖐️ Severe Bleeding: Apply firm direct pressure with a clean cloth.
• 💧 Burns: Cool with tap water for 20 minutes.
• 🛌 Unconscious but Breathing: Roll victim onto their side (Recovery Position).

Type 'CPR', 'Bleeding', 'Choking', 'Burns', 'Snake bite', or 'Stroke' for detailed offline steps.
""";
  }
}
