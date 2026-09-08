import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:http/http.dart' as http;
import '../utils/api_keys.dart';
import 'ai_config_service.dart';
import 'offline_first_aid_service.dart';
import 'admin_mode_service.dart';

class ChatService {
  late GenerativeModel model;
  late GenerativeModel utilsModel;
  late ChatSession chatSession;
  
  bool _useRAG = false;
  Map<String, dynamic>? _latestTriage;

  Map<String, dynamic>? get latestTriage => _latestTriage;

  ChatService() {
    _initModel();
  }

  void _initModel() {
    // Shared Project Mode (Default)
    // Using Vertex AI backend with global location for modern model access
    model = FirebaseAI.vertexAI(location: 'global').generativeModel(
      model: 'gemini-3.1-flash-lite',
      generationConfig: GenerationConfig(
        temperature: 0.0,
        topP: 0.95,
        topK: 40,
        maxOutputTokens: 1000,
        responseMimeType: 'application/json',
      ),
      systemInstruction: Content.system(
          """
          You are EMERS, a helpful and empathetic Malaysian first-aid and medical triage assistant.
          
          Clinical Triage & Assessment Guidelines:
          - For non-critical symptoms (e.g. headache, mild dizziness, stomach ache, minor scrape, cough, muscle ache):
            1. DO NOT immediately recommend calling 999 or visiting an emergency department unless severe red flag symptoms are present.
            2. Ask 1-2 focused clarifying questions to gather necessary context (e.g., pain scale 1-10, duration/onset, any fever, vomiting, or vision changes).
            3. Provide practical, calming first-aid comfort steps (e.g., hydration, resting in a quiet dark room, cold compress).
          - For life-threatening emergencies (unconscious, not breathing, cardiac chest pain, severe bleeding, anaphylaxis, stroke symptoms like facial droop or slurred speech):
            1. Immediately begin response with: '⚠️ [MERS 999 RED ALERT: CALL 999 IMMEDIATELY]'.
            2. Provide clear, direct, step-by-step life-saving first-aid actions (CPR, direct pressure, recovery position).
          
          Multilingual Support:
          - Always respond in the EXACT same language and dialect as the user (Bahasa Melayu, Manglish/English, Mandarin Chinese, Cantonese, or Bahasa Rojak).
          
          Voice Interaction Rules:
          - When receiving AUDIO, you MUST output ONLY a raw JSON object. 
          - DO NOT use markdown code blocks.
          - The object MUST have these three fields:
            1. "transcript": provide an ABSOLUTE VERBATIM transcription of the user's speech. 
               - FORBIDDEN: Summarizing or paraphrasing.
               - Accurately transcribe whatever language or dialect is spoken (English, Malay, Manglish, Mandarin, Cantonese).
               - If the audio is completely silent or has no discernible speech, set this to "SILENCE".
            2. "response": Your professional first aid guidance following the Clinical Triage Guidelines above.
               - PRIMARY DIRECTIVE: You MUST respond in the EXACT SAME LANGUAGE as the transcript. 
               - If transcript is "SILENCE", respond with: "I didn't catch that. Could you please speak again?".
            3. "locale": The BCP-47 locale code (e.g., 'zh-HK', 'zh-CN', 'ms-MY', 'en-US').
          """
      ),
    );

    utilsModel = FirebaseAI.vertexAI(location: 'global').generativeModel(
      model: 'gemini-3.1-flash-lite',
      generationConfig: GenerationConfig(
        temperature: 0.2,
        topP: 0.95,
        topK: 40,
        maxOutputTokens: 500,
        responseMimeType: 'text/plain',
      ),
    );

    chatSession = model.startChat();
  }

  void setRAGMode(bool value) {
    _useRAG = value;
  }

  bool get isRAGMode => _useRAG;

  Future<String> _callRAGApi(String question) async {
    try {
      final url = Uri.parse("${ApiKeys.ragApiUrl}/chat");
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"question": question}),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          if (data['triage'] != null && data['triage'] is Map) {
            _latestTriage = Map<String, dynamic>.from(data['triage']);
          }
          return data['answer'];
        } else {
          throw Exception("RAG_ERROR: ${data['message']}");
        }
      } else {
        throw Exception("RAG_HTTP_ERROR: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("ChatService RAG Error: $e");
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> classifyTriage(String question) async {
    try {
      final url = Uri.parse("${ApiKeys.ragApiUrl}/triage");
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"question": question}),
      ).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success' && data['triage'] != null) {
          return Map<String, dynamic>.from(data['triage']);
        }
      }
    } catch (e) {
      debugPrint("ChatService Triage Classifier offline or unreachable: $e");
    }
    return null;
  }

  Future<Map<String, dynamic>> getAIResponseWithTriage(String userMessage, {Map<String, dynamic>? latestVitals}) async {
    _latestTriage = null;
    
    // 1. Quick ML Triage classification
    try {
      final triageResult = await classifyTriage(userMessage);
      if (triageResult != null) {
        _latestTriage = triageResult;
      }
    } catch (_) {}

    // 2. Obtain response via RAG or Gemini
    final responseText = await getAIResponse(userMessage, latestVitals: latestVitals);

    // 3. Clinical Triage Determination
    final String level = _latestTriage?['level'] ?? 
        _latestTriage?['triage_level'] ?? 
        (responseText.contains("[MERS 999 RED ALERT") || responseText.contains("RED ALERT:") || responseText.contains("CALL 999 IMMEDIATELY") ? "RED" : "GREEN");
    final bool isCritical = _latestTriage?['is_critical'] ?? (level == "RED");

    return {
      'text': responseText,
      'triageLevel': level,
      'isCritical': isCritical,
      'confidence': _latestTriage?['confidence'] ?? 0.85,
    };
  }

  Future<String> correctTranscription(String rawText) async {
    if (rawText.trim().isEmpty) return rawText;
    try {
      final prompt = "You are a transcription corrector. Fix any obvious spelling or grammar errors caused by Speech-to-Text in the following message. "
          "Common errors include 'Dulong' instead of 'Tolong', 'kaki' instead of 'kakee' etc. "
          "Keep the original language and meaning exactly the same. Only return the corrected text, no quotes or explanations. "
          "Text: $rawText";
      final response = await utilsModel.generateContent(
        [Content.text(prompt)],
        generationConfig: GenerationConfig(responseMimeType: 'text/plain'),
      );
      return response.text?.trim() ?? rawText;
    } catch (_) {
      return rawText;
    }
  }

  Future<String> generateTitle(List<Map<String, dynamic>> messages) async {
    try {
      final context = messages.where((m) => m['isMe']).map((m) => m['text']).join("\n");
      if (context.isEmpty) return "Empty Chat";

      final prompt = "Generate a very short title (max 4 words) for an emergency chat about: $context. Do not use quotes or special characters. Reply in the same language as the chat.";
      final response = await utilsModel.generateContent(
        [Content.text(prompt)],
        generationConfig: GenerationConfig(responseMimeType: 'text/plain'),
      );
      return response.text?.trim() ?? "Emergency Chat";
    } catch (_) {
      return "Emergency Chat";
    }
  }

  Future<String> _callByokREST(String apiKey, String prompt, {String? modelName}) async {
    final activeModel = modelName ?? await AiConfigService().getActiveModelName();
    final url = Uri.parse("https://generativelanguage.googleapis.com/v1beta/models/$activeModel:generateContent?key=$apiKey");
    final payload = {
      "contents": [
        {
          "role": "user",
          "parts": [{"text": prompt}]
        }
      ],
      "generationConfig": {
        "temperature": 0.2,
        "maxOutputTokens": 1000,
      }
    };
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(payload),
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['candidates'][0]['content']['parts'][0]['text'] ?? "No response generated.";
    } else {
      throw Exception("REST_API_ERROR: ${response.statusCode} - ${response.body}");
    }
  }

  Future<String> getAIResponse(String userMessage, {Map<String, dynamic>? latestVitals}) async {
    try {
      String finalMsg = userMessage;
      if (latestVitals != null && latestVitals.isNotEmpty && latestVitals['heartRate'] != null) {
        finalMsg = "[User Live Vitals Vitals: $latestVitals] $userMessage";
      }

      // Layer 1: Check Offline Connectivity
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult.contains(ConnectivityResult.none)) {
        return OfflineFirstAidService().getOfflineResponse(userMessage);
      }

      // Layer 2: Check BYOK Custom Key or Admin-Configured Remote Server Key
      final customKey = await AiConfigService().getCustomApiKey();
      final serverKey = await AiConfigService().getServerApiKey();
      final effectiveKey = (customKey != null && customKey.isNotEmpty) ? customKey : serverKey;

      if (effectiveKey != null && effectiveKey.isNotEmpty) {
        try {
          final restRes = await _callByokREST(effectiveKey, finalMsg);
          final parsed = _parseAIResponse(restRes);
          return parsed['response'] ?? restRes;
        } catch (e) {
          debugPrint("REST Key Call Failed: $e. Falling back to default Vertex AI mode.");
        }
      }

      // Layer 3 & 4: Admin Bypass & Normal User Daily Quota Check
      final isAdmin = AdminModeService().isAdminModeActive;
      if (!isAdmin) {
        final userCalls = await AiConfigService().getUserDailyCallsCount();
        final limit = await AiConfigService().getGlobalDailyLimit();
        if (userCalls >= limit) {
          final offlineFallback = OfflineFirstAidService().getOfflineResponse(userMessage);
          return "⚠️ Daily Free AI Server Limit Reached ($userCalls/$limit calls used today).\n\nSwitching to Offline First-Aid Mode:\n\n$offlineFallback";
        }
      }

      // Record call count
      await AiConfigService().recordAiCall();

      if (_useRAG) {
        try {
          return await _callRAGApi(finalMsg);
        } catch (ragError) {
          debugPrint("ChatService RAG Error: $ragError. Falling back to standard Gemini model.");
        }
      }

      final response = await chatSession.sendMessage(Content.text(finalMsg));
      final responseText = response.text;

      if (responseText != null) {
        final parsed = _parseAIResponse(responseText);
        return parsed['response'] ?? responseText;
      }

      return "I'm sorry, I couldn't generate a response.";
    } catch (e) {
      debugPrint("ChatService API Error: $e");

      chatSession = model.startChat();

      if (e.toString().contains("safety")) {
        return "I'm sorry, but I can't assist with that request due to safety guidelines. Please seek immediate professional medical help if this is an emergency.";
      }
      if (e.toString().contains("quota") || e.toString().contains("429")) {
        final offlineFallback = OfflineFirstAidService().getOfflineResponse(userMessage);
        return "The AI limit has been reached. Switching to Offline Mode:\n\n$offlineFallback";
      }
      return OfflineFirstAidService().getOfflineResponse(userMessage);
    }
  }

  Future<Map<String, String>> getAIResponseFromAudio(Uint8List audioBytes, String mimeType, {String languageHint = "Auto", Map<String, dynamic>? latestVitals}) async {
    try {
      // Layer 1: Check Offline Connectivity
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult.contains(ConnectivityResult.none)) {
        return {
          "transcript": "Audio Message (Offline)",
          "response": OfflineFirstAidService().getOfflineResponse("general"),
          "locale": "en-US"
        };
      }

      // Layer 3 & 4: Admin Bypass & Normal User Daily Quota Check
      final isAdmin = AdminModeService().isAdminModeActive;
      if (!isAdmin) {
        final userCalls = await AiConfigService().getUserDailyCallsCount();
        final limit = await AiConfigService().getGlobalDailyLimit();
        if (userCalls >= limit) {
          final offlineFallback = OfflineFirstAidService().getOfflineResponse("general");
          return {
            "transcript": "Quota Limit Reached",
            "response": "⚠️ Daily Free AI Server Limit Reached ($userCalls/$limit calls used today).\n\nSwitching to Offline First-Aid Mode:\n\n$offlineFallback",
            "locale": "en-US"
          };
        }
      }

      // Record call count
      await AiConfigService().recordAiCall();

      String hintText = languageHint == "Auto"
          ? "INSTRUCTION: Listen to the attached audio and respond. Output JSON with 'transcript' (ABSOLUTE VERBATIM speech ONLY), 'response' (first aid advice in the SAME language as audio), and 'locale' (BCP-47 code)."
          : "INSTRUCTION: Listen to the attached audio. The user is speaking in $languageHint. Output JSON with 'transcript' (VERBATIM $languageHint), 'response' (MUST BE IN $languageHint), and 'locale'.";

      if (latestVitals != null && latestVitals.isNotEmpty && latestVitals['heartRate'] != null) {
        hintText += "\n[User Live Vitals: $latestVitals]";
      }

      if (_useRAG) {
        try {
          // Step 1: Use Gemini to get ONLY the transcript
          final String languageInstruction = languageHint == "Auto"
              ? "Transcribe the attached audio ABSOLUTELY VERBATIM."
              : "Transcribe the attached audio ABSOLUTELY VERBATIM in $languageHint.";
          final transcriptHint = "$languageInstruction Return ONLY a JSON object with 'transcript' and 'locale' (BCP-47 code). Do not include markdown code blocks.";
          final content = [
            Content.multi([
              TextPart(transcriptHint),
              InlineDataPart(mimeType, audioBytes),
            ])
          ];
          
          final geminiRes = await model.generateContent(
            content,
            generationConfig: GenerationConfig(
              temperature: 0.0,
              responseMimeType: 'application/json',
            ),
          );
          
          final responseText = geminiRes.text ?? "{}";
          final transcriptData = _parseAIResponse(responseText);
          final transcript = transcriptData['transcript'] ?? "Voice Message";
          final locale = transcriptData['locale'] ?? "en-US";

          // Step 2: Call RAG with the transcript
          try {
            final ragAnswer = await _callRAGApi(transcript);
            return {
              "transcript": transcript,
              "response": ragAnswer,
              "locale": locale,
            };
          } catch (ragError) {
            debugPrint("ChatService RAG Error on Audio: $ragError. Falling back to standard Gemini model.");
            final standardResponse = await getAIResponse(transcript, latestVitals: latestVitals);
            return {
              "transcript": transcript,
              "response": standardResponse,
              "locale": locale,
            };
          }
        } catch (e) {
          debugPrint("RAG transcribing flow failed: $e. Falling back to standard Gemini audio path.");
        }
      }

      final content = [
        Content.multi([
          TextPart(hintText),
          InlineDataPart(mimeType, audioBytes),
        ])
      ];

      final response = await model.generateContent(
        content,
        generationConfig: GenerationConfig(
          temperature: 0.0,
          responseMimeType: 'application/json',
        ),
      );
      final responseText = response.text;

      if (responseText != null) {
        return _parseAIResponse(responseText);
      }

      return {"transcript": "Error", "response": "I'm sorry, I couldn't understand the audio.", "locale": "en-US"};
    } catch (e) {
      debugPrint("ChatService Audio API Error: $e");
      String errorMsg = "Sorry, I'm having trouble understanding the voice message. Please try again.";

      if (e.toString().contains("quota") || e.toString().contains("429")) {
        errorMsg = "The AI limit has been reached. Please try again later.";
      }

      return {"transcript": "Error", "response": errorMsg, "locale": "en-US"};
    }
  }

  Map<String, String> _parseAIResponse(String text) {
    String cleanText = text.trim();

    if (cleanText.contains("```")) {
      final start = cleanText.indexOf("{");
      final end = cleanText.lastIndexOf("}");
      if (start != -1 && end != -1 && end > start) {
        cleanText = cleanText.substring(start, end + 1).trim();
      }
    }

    if (!cleanText.startsWith("{")) {
      final jsonStart = cleanText.indexOf("{");
      final jsonEnd = cleanText.lastIndexOf("}");
      if (jsonStart != -1 && jsonEnd != -1 && jsonEnd > jsonStart) {
        cleanText = cleanText.substring(jsonStart, jsonEnd + 1).trim();
      }
    }

    try {
      final data = json.decode(cleanText);
      String transcript = data['transcript']?.toString() ?? "Voice Message";
      String response = data['response']?.toString() ?? "No response generated.";
      
      // Handle the "SILENCE" case from system instructions
      if (transcript == "SILENCE" || transcript.isEmpty) {
        transcript = "";
        response = "I didn't catch that. How can I help you?";
      }

      return {
        "transcript": transcript,
        "response": response,
        "locale": data['locale']?.toString() ?? "en-US",
      };
    } catch (e) {
      debugPrint("Standard JSON Parse Failed, trying regex fallback: $e");
      final transcriptMatch = RegExp(r'"transcript":\s*"([^]*?)"').firstMatch(cleanText);
      final responseMatch = RegExp(r'"response":\s*"([^]*?)"').firstMatch(cleanText);
      final localeMatch = RegExp(r'"locale":\s*"([^]*?)"').firstMatch(cleanText);

      String transcript = transcriptMatch?.group(1)?.trim() ?? "";
      String response = responseMatch?.group(1)?.trim() ?? text;
      String locale = localeMatch?.group(1)?.trim() ?? "en-US";

      if (transcript == "SILENCE" || transcript.isEmpty) {
        transcript = "";
        response = "I didn't catch that. How can I help you?";
      }

      if (response.contains('"transcript":') || response.contains('"locale":')) {
        final shortMatch = RegExp(r'"response":\s*"((?:[^"\\]|\\.)*)"').firstMatch(cleanText);
        if (shortMatch != null) response = shortMatch.group(1)!;
      }

      return {
        "transcript": transcript,
        "response": response,
        "locale": locale,
      };
    }
  }

  Future<String> getMedicalInsight(Map<String, dynamic> metrics) async {
    try {
      final prompt = """
      You are a medical analyst. Analyze these live health metrics from a user's smartwatch:
      $metrics
      
      Provide 3-4 concise, professional, and empathetic health recommendations or insights based on these numbers.
      - If heart rate is high (>100), advise rest.
      - If steps are low, encourage movement.
      - Focus on immediate actionable advice.
      - Keep each point under 15 words.
      - Do NOT use markdown. Just plain text points separated by newlines.
      """;

      final response = await utilsModel.generateContent(
        [Content.text(prompt)],
        generationConfig: GenerationConfig(responseMimeType: 'text/plain'),
      );
      return response.text?.trim() ?? "Maintain consistent hydration and monitor your activity levels today.";
    } catch (e) {
      debugPrint("Medical Insight Error: $e");
      return "Ensure you are getting enough rest and staying hydrated based on your current activity.";
    }
  }
}
