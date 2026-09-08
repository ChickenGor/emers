import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:emers2/services/chat_services.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../widgets/common_widgets.dart';
import 'injury_scan_page.dart';
import '../utils/app_design.dart';
import '../utils/api_keys.dart';
import '../services/ai_config_service.dart';
import '../services/admin_mode_service.dart';

enum ChatView { chat, history, settings }

class SafetyChatPage extends StatefulWidget {
  final Function(bool) onThemeChanged;
  final List<CameraDescription> cameras;
  final VoidCallback? onBack;
  final String? initialMessage;

  const SafetyChatPage({
    super.key,
    required this.onThemeChanged,
    required this.cameras,
    this.onBack,
    this.initialMessage,
  });

  @override
  State<SafetyChatPage> createState() => _SafetyChatPageState();
}

class _SafetyChatPageState extends State<SafetyChatPage> with SingleTickerProviderStateMixin {
  ChatView _currentView = ChatView.chat;
  ChatService? _chatService;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  final AudioRecorder _audioRecorder = AudioRecorder();
  final FlutterTts _flutterTts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<Amplitude>? _amplitudeSubscription;

  late AnimationController _sphereAnimationController;
  Timer? _recordTimer;
  int _recordSeconds = 0;
  String _userName = "User";
  String? _userPhotoUrl;

  final List<String> _suggestedQuestions = [
    "How to perform CPR on an adult?",
    "How to treat a second-degree burn?",
    "What are the warning signs of a stroke?",
    "What to do when someone is choking?",
  ];

  final List<Map<String, dynamic>> _messages = [];
  List<dynamic> _chatHistory = [];
  bool _isTyping = false;
  bool _isListening = false;
  String _liveTranscript = "";
  bool _isLoadingHistory = false;
  bool _isSpeaking = false;
  bool _isHolding = false;
  String? _speakingMessageText;
  
  double _currentAmplitude = 0.1;
  String _visualizerStyle = "Dotted Sphere";
  
  String _selectedPersona = "Aria (Warm)";
  List<dynamic> _availableVoices = [];

  String _selectedLanguage = "Auto";
  bool _useRAG = false;
  bool _isAdmin = false;
  String _customApiKey = "";
  Map<String, dynamic>? _latestVitals;

  @override
  void initState() {
    super.initState();
    _sphereAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    AdminModeService().adminModeNotifier.addListener(_onAdminStatusChanged);
    _loadHistory();
    _loadSettings();
    _initTTS();
    _loadLatestVitals();
  }

  void _onAdminStatusChanged() {
    if (mounted) {
      setState(() {
        _isAdmin = AdminModeService().isAdminModeActive;
      });
    }
  }

  Future<void> _loadLatestVitals() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          setState(() {
            _latestVitals = {
              'heartRate': data['latestHeartRate'],
              'steps': data['latestSteps'],
              'bloodOxygen': data['latestBloodOxygen'],
              'bodyTemperature': data['latestBodyTemperature'],
              'bloodPressureSystolic': data['latestBloodPressureSystolic'],
              'bloodPressureDiastolic': data['latestBloodPressureDiastolic'],
              'deviceName': data['latestDevice'],
            };
          });
        }
      } catch (e) {
        debugPrint("Error loading latest vitals for sensor fusion: $e");
      }
    }
  }

  Future<void> _initTTS() async {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (mounted && _isSpeaking) {
          setState(() {
            _isSpeaking = false;
            _speakingMessageText = null;
          });
        }
      }
    });
    if (!kIsWeb && Platform.isAndroid) {
      await _flutterTts.setEngine("com.google.android.tts");
    }
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setSpeechRate(0.5);
    _flutterTts.setStartHandler(() => setState(() => _isSpeaking = true));
    _flutterTts.setCompletionHandler(() {
      if (mounted) {
        setState(() {
          _isSpeaking = false;
          _speakingMessageText = null;
        });
      }
    });
    _flutterTts.setErrorHandler((msg) {
      debugPrint("TTS Error: $msg");
      if (mounted) {
        setState(() {
          _isSpeaking = false;
          _speakingMessageText = null;
        });
      }
    });
    await _discoverVoices();
  }

  Future<void> _discoverVoices() async {
    try {
      var voices = await _flutterTts.getVoices;
      if (voices == null || (voices is List && voices.isEmpty)) {
        await Future.delayed(const Duration(milliseconds: 800));
        voices = await _flutterTts.getVoices;
      }
      if (voices != null && mounted) {
        setState(() {
          _availableVoices = voices;
        });
      }
    } catch (e) {
      debugPrint("Error discovering voices: $e");
    }
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final user = FirebaseAuth.instance.currentUser;
    final storedName = prefs.getString('user_name') ?? user?.displayName ?? "User";
    final byokKey = await AiConfigService().getCustomApiKey() ?? '';
    final adminActive = AdminModeService().isAdminModeActive;

    setState(() {
      _userName = storedName.split(' ').first;
      _userPhotoUrl = prefs.getString('user_photo') ?? user?.photoURL;
      _visualizerStyle = prefs.getString('preferred_visualizer_style') ?? "Dotted Sphere";
      _selectedPersona = prefs.getString('preferred_voice_persona') ?? "Aria (Warm)";
      _useRAG = prefs.getBool('use_rag_mode') ?? false;
      _customApiKey = byokKey;
      _isAdmin = adminActive;
    });
    _ensureChatServiceSync();
  }

  Future<void> _toggleRAG(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('use_rag_mode', value);
    setState(() {
      _useRAG = value;
    });
    _chatService?.setRAGMode(value);
  }

  Future<void> _saveStyle(String style) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('preferred_visualizer_style', style);
    setState(() {
      _visualizerStyle = style;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initChatService();
  }

  @override
  void dispose() {
    AdminModeService().adminModeNotifier.removeListener(_onAdminStatusChanged);
    _sphereAnimationController.dispose();
    _recordTimer?.cancel();
    _amplitudeSubscription?.cancel();
    _audioRecorder.dispose();
    _flutterTts.stop();
    _audioPlayer.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _ensureChatServiceSync() {
    _chatService ??= ChatService();
    _chatService!.setRAGMode(_useRAG);
  }

  void _initChatService() {
    try {
      final locale = Localizations.maybeLocaleOf(context);
      String welcome = "Hello! I am your EMERA AI assistant. How can I help you today?";
      if (locale?.languageCode == 'ms') {
        welcome = "Halo! Saya pembantu AI EMERA anda. Bagaimana saya boleh bantu anda hari ini?";
      } else if (locale?.languageCode == 'zh') {
        welcome = "你好！我是您的 EMERA AI 助手。今天有什么我可以帮您的吗？";
      }
      _ensureChatServiceSync();
      if (_messages.isEmpty) {
        _addBotMessage(welcome);
        if (widget.initialMessage != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _messageController.text = widget.initialMessage!;
            _sendMessage();
          });
        }
      }
    } catch (e) {
      debugPrint("Error initializing chat service: $e");
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoadingHistory = true);
    final prefs = await SharedPreferences.getInstance();
    final String? historyJson = prefs.getString('emera_chat_sessions');
    if (historyJson != null) {
      setState(() {
        _chatHistory = json.decode(historyJson);
      });
    }
    setState(() => _isLoadingHistory = false);
  }

  Future<void> _saveCurrentSession() async {
    bool hasUserMessage = _messages.any((m) => m['isMe'] == true);
    if (!hasUserMessage) return;
    final prefs = await SharedPreferences.getInstance();
    _chatService ??= ChatService();
    String title = await _chatService!.generateTitle(_messages);
    final newSession = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'timestamp': DateTime.now().toIso8601String(),
      'preview': title,
      'messages': _messages.map((m) => {
        'text': m['text'],
        'isMe': m['isMe'],
        'time': (m['time'] as DateTime).toIso8601String(),
      }).toList(),
    };
    setState(() {
      _chatHistory.insert(0, newSession);
    });
    await prefs.setString('emera_chat_sessions', json.encode(_chatHistory));
    setState(() {
      _messages.clear();
      _initChatService();
    });
  }

  Future<void> _deleteSession(String id) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _chatHistory.removeWhere((s) => s['id'] == id);
    });
    await prefs.setString('emera_chat_sessions', json.encode(_chatHistory));
  }

  void _addBotMessage(String text) {
    setState(() {
      _messages.add({'text': text, 'isMe': false, 'time': DateTime.now()});
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _startRecording() async {
    if (_isSpeaking) {
      await _stopSpeaking();
    }
    if (!_isListening) {
      if (await _audioRecorder.hasPermission()) {
        String path = '';
        if (!kIsWeb) {
          final directory = await getTemporaryDirectory();
          path = '${directory.path}/emera_voice_temp.wav';
          final oldFile = File(path);
          if (await oldFile.exists()) {
            try {
              await oldFile.delete();
            } catch (_) {}
          }
        }
        const config = RecordConfig(
          encoder: AudioEncoder.wav, 
          sampleRate: 16000, 
          numChannels: 1,
        );
        try {
          await _audioRecorder.start(config, path: path);
        } catch (e) {
          debugPrint("AudioRecorder start error: $e");
          return;
        }
        HapticFeedback.mediumImpact();
        
        _amplitudeSubscription = _audioRecorder.onAmplitudeChanged(const Duration(milliseconds: 50)).listen((amp) {
          if (mounted) {
            setState(() {
              double raw = (amp.current + 50).clamp(0.0, 40.0) / 40.0;
              _currentAmplitude = lerpDouble(_currentAmplitude, raw, 0.08) ?? raw;
            });
          }
        });
        _recordSeconds = 0;
        _recordTimer?.cancel();
        _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
          if (mounted) setState(() => _recordSeconds++);
        });
        setState(() {
          _isListening = true;
        });
      }
    }
  }

  void _cancelVoiceRecording() {
    _recordTimer?.cancel();
    _amplitudeSubscription?.cancel();
    _audioRecorder.stop();
    setState(() {
      _isListening = false;
      _currentAmplitude = 0.1;
      _liveTranscript = "";
    });
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    if (_isListening) {
      debugPrint("SafetyChat: Stopping recording...");
      await _amplitudeSubscription?.cancel();
      
      final path = await _audioRecorder.stop();
      HapticFeedback.lightImpact();

      setState(() {
        _isListening = false;
        _currentAmplitude = 0.1;
      });

      if (path != null) {
        if (!kIsWeb) {
          final file = File(path);
          if (await file.exists()) {
            final size = await file.length();
            debugPrint("SafetyChat: Audio recorded, size: $size bytes");
            if (size < 500) {
              debugPrint("SafetyChat: Recording too short ($size bytes), ignoring.");
              return;
            }
          }
        }
        _sendAudioMessage(path);
      }
    }
  }

  Future<void> _sendAudioMessage(String path) async {
    // Determine the text to show while processing
    final initialText = _liveTranscript.isNotEmpty ? _liveTranscript : "🎤 Analyzing voice...";

    setState(() {
      _messages.add({'text': initialText, 'isMe': true, 'time': DateTime.now()});
      _isTyping = true;
    });
    _scrollToBottom();

    _ensureChatServiceSync();
    
    try {
      Uint8List audioBytes;
      if (kIsWeb) {
        final response = await http.get(Uri.parse(path));
        audioBytes = response.bodyBytes;
      } else {
        final file = File(path);
        if (!await file.exists()) {
          throw Exception("Audio file not found at $path");
        }
        audioBytes = await file.readAsBytes();
      }
      
      debugPrint("SafetyChat: Sending ${audioBytes.length} bytes of audio to Gemini...");

      final result = await _chatService!.getAIResponseFromAudio(
        audioBytes, 
        'audio/wav', 
        languageHint: _selectedLanguage,
        latestVitals: _latestVitals,
      );
      
      debugPrint("SafetyChat: AI Result received: $result");

      String cleanTranscript = result['transcript'] ?? "";
      if (cleanTranscript.isEmpty || cleanTranscript == "SILENCE" || cleanTranscript == "Error") {
        cleanTranscript = "Voice message";
      }

      Map<String, dynamic>? triageResult;
      if (cleanTranscript.isNotEmpty && cleanTranscript != "Voice message") {
        try {
          triageResult = await _chatService!.classifyTriage(cleanTranscript);
        } catch (_) {}
      }

      setState(() {
        _isTyping = false;
        
        // Update user message with verbatim transcription
        _messages.last['text'] = cleanTranscript;
        
        // Add AI response
        if (result['response'] != null && result['response']!.isNotEmpty) {
          final respText = result['response']!;
          final bool isCrit = respText.contains("[MERS 999 RED ALERT") || 
                              respText.contains("RED ALERT:") || 
                              triageResult?['is_critical'] == true;
          final String triageLevel = triageResult?['level'] ?? 
                                     triageResult?['triage_level'] ?? 
                                     _chatService?.latestTriage?['level'] ?? 
                                     (isCrit ? "RED" : "GREEN");
          final bool isCritical = triageResult?['is_critical'] ?? (triageLevel == "RED");

          _messages.add({
            'text': respText, 
            'isMe': false, 
            'time': DateTime.now(),
            'triage': triageLevel,
            'isCritical': isCritical,
            'confidence': triageResult?['confidence'] ?? 0.85,
          });
          _speak(respText, detectedLocale: result['locale']);
        } else {
          _addBotMessage("I heard you, but I couldn't generate first-aid advice. Could you please repeat that?");
        }
      });
      _scrollToBottom();
    } catch (e) {
      debugPrint("Multimodal Send Error: $e");
      
      if (_liveTranscript.isNotEmpty) {
        debugPrint("SafetyChat: Falling back to local STT transcription: $_liveTranscript");
        try {
          final responseData = await _chatService!.getAIResponseWithTriage(_liveTranscript, latestVitals: _latestVitals);
          setState(() {
            _isTyping = false;
            _messages.last['text'] = _liveTranscript;
            _messages.add({
              'text': responseData['text'],
              'isMe': false,
              'time': DateTime.now(),
              'triage': responseData['triageLevel'],
              'isCritical': responseData['isCritical'],
            });
          });
          _scrollToBottom();
          return;
        } catch (innerError) {
          debugPrint("SafetyChat: Fallback text query also failed: $innerError");
        }
      }
      
      setState(() => _isTyping = false);
      _addBotMessage("I'm sorry, I'm having trouble understanding the voice message. Please check your connection and try again.");
    }
  }

  String _cleanTextForSpeech(String text) {
    return text
        .replaceAll(RegExp(r'[*_#`~]'), '')
        .replaceAll(RegExp(r'\[([^\]]+)\]\([^\)]+\)'), r'$1')
        .replaceAll(RegExp(r'[\u2600-\u27BF\uE000-\uF8FF\uFE00-\uFE0F\uD83C-\uDBFF\uDC00-\uDFFF]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> _speak(String text, {String? detectedLocale, String? persona}) async {
    await _stopSpeaking();

    final cleanText = _cleanTextForSpeech(text);
    if (cleanText.isEmpty) return;

    setState(() {
      _isSpeaking = true;
      _speakingMessageText = text;
    });

    final activePersona = persona ?? _selectedPersona;

    // 1. Ultra-Realistic Neural Speech Synthesis via Edge-TTS Backend
    try {
      final uri = Uri.parse("${ApiKeys.ragApiUrl}/tts");
      final response = await http.post(
        uri,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "text": cleanText,
          "persona": activePersona,
          "lang": detectedLocale ?? "auto",
        }),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200 && response.bodyBytes.length > 300) {
        await _audioPlayer.play(BytesSource(response.bodyBytes));
        return;
      }
    } catch (e) {
      debugPrint("Neural TTS unavailable, falling back to local TTS: $e");
    }

    // 2. Offline Fallback: Local Device TTS with natural pitch (no metallic distortion)
    String langCode = detectedLocale ?? "en-US";
    if (detectedLocale == null) {
      if (RegExp(r'[\u4e00-\u9fa5]').hasMatch(cleanText)) {
        langCode = "zh-CN";
      } else if (cleanText.toLowerCase().contains("anda") || cleanText.toLowerCase().contains("saya")) {
        langCode = "ms-MY";
      }
    }
    if (langCode == "zh-HK" || (langCode.startsWith("zh") && cleanText.contains(RegExp(r'[咗嗰啲哋嚟]')))) {
      langCode = "yue-HK";
    }

    await _flutterTts.setLanguage(langCode);
    try {
      final bestVoice = _getBestVoice(langCode, activePersona);
      if (bestVoice != null) {
        await _flutterTts.setVoice(bestVoice);
      }
    } catch (e) {
      debugPrint("Error setting fallback voice: $e");
    }
    await _flutterTts.setPitch(1.0);
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.speak(cleanText);
  }

  Future<void> _stopSpeaking() async {
    try {
      await _audioPlayer.stop();
    } catch (_) {}
    try {
      await _flutterTts.stop();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isSpeaking = false;
        _speakingMessageText = null;
      });
    }
  }

  Map<String, String>? _getBestVoice(String langCode, String persona) {
    if (_availableVoices.isEmpty) return null;
    final isMale = persona.contains("Guy") || persona.contains("Eric");
    final targetLang = langCode.toLowerCase();
    final baseLang = langCode.split('-')[0].toLowerCase();
    var candidates = _availableVoices.where((v) {
      final locale = (v['locale'] ?? "").toString().toLowerCase().replaceAll('_', '-');
      return locale == targetLang || (targetLang == "yue-hk" && locale == "zh-hk");
    }).toList();
    if (candidates.isEmpty) {
      candidates = _availableVoices.where((v) {
        final locale = (v['locale'] ?? "").toString().toLowerCase().replaceAll('_', '-');
        return locale.startsWith(baseLang);
      }).toList();
    }
    if (candidates.isEmpty) return null;
    if (baseLang == 'zh') {
      final bool isCantonese = targetLang.contains('hk') || targetLang.contains('yue');
      candidates = candidates.where((v) {
        final name = v['name'].toString().toLowerCase();
        final locale = v['locale'].toString().toLowerCase();
        if (isCantonese) {
          return name.contains('cantonese') || name.contains('hk') || locale.contains('hk');
        } else {
          return !name.contains('cantonese') && !name.contains('hk') && !locale.contains('hk');
        }
      }).toList();
      if (candidates.isEmpty) {
        candidates = _availableVoices.where((v) => v['locale'].toString().toLowerCase().startsWith('zh')).toList();
      }
    }
    final genderPattern = isMale ? RegExp(r'male|iol|low|man') : RegExp(r'female|sfg|woman');
    var finalMatches = candidates.where((v) {
      final name = v['name'].toString().toLowerCase();
      return genderPattern.hasMatch(name);
    }).toList();
    if (finalMatches.isEmpty) finalMatches = candidates;
    finalMatches.sort((a, b) {
      final aName = a['name'].toString().toLowerCase();
      final bName = b['name'].toString().toLowerCase();
      int aScore = (aName.contains("network") ? 2 : 0) + (aName.contains("google") ? 1 : 0);
      int bScore = (bName.contains("network") ? 2 : 0) + (bName.contains("google") ? 1 : 0);
      return bScore.compareTo(aScore);
    });
    if (finalMatches.isNotEmpty) {
      if (finalMatches.length >= 2) {
        if (persona.contains("Aria") || persona.contains("Guy")) {
          return Map<String, String>.from(finalMatches[0]);
        } else {
          return Map<String, String>.from(finalMatches[1]);
        }
      }
      return Map<String, String>.from(finalMatches.first);
    }
    return Map<String, String>.from(candidates.first);
  }

  Future<void> _previewVoice(String persona) async {
    final nameOnly = persona.split(' ')[0];
    final sampleText = "Hi, I am $nameOnly. How can I help you today?";
    await _speak(sampleText, detectedLocale: "en-US", persona: persona);
  }

  Future<void> _savePersona(String persona) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('preferred_voice_persona', persona);
    setState(() {
      _selectedPersona = persona;
    });
    _previewVoice(persona);
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;
    if (_isSpeaking) await _stopSpeaking();
    final userMsg = _messageController.text;
    setState(() {
      _messages.add({'text': userMsg, 'isMe': true, 'time': DateTime.now()});
      _messageController.clear();
      _isTyping = true;
    });
    _scrollToBottom();
    _ensureChatServiceSync();
    try {
      final responseData = await _chatService!.getAIResponseWithTriage(userMsg, latestVitals: _latestVitals);
      setState(() {
        _isTyping = false;
        _messages.add({
          'text': responseData['text'],
          'isMe': false,
          'time': DateTime.now(),
          'triage': responseData['triageLevel'],
          'isCritical': responseData['isCritical'],
          'confidence': responseData['confidence'],
        });
      });
      _scrollToBottom();
    } catch (e) {
      setState(() => _isTyping = false);
      _addBotMessage("I'm sorry, I'm having trouble connecting right now. Please try again or use our SOS features.");
    }
  }

  // --- BUILD METHODS ---

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isListening) {
          _cancelVoiceRecording();
        } else if (_currentView == ChatView.history) {
          setState(() => _currentView = ChatView.settings);
        } else if (_currentView == ChatView.settings) {
          setState(() => _currentView = ChatView.chat);
        } else {
          if (widget.onBack != null) {
            widget.onBack!();
          } else {
            Navigator.of(context).pop();
          }
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: _buildAtmosphericBackground(
          isDark: isDark,
          child: Column(
            children: [
              _buildTopBar(isDark),
              Expanded(
                child: Stack(
                  children: [
                    Column(
                      children: [
                        Expanded(
                          child: _buildCurrentView(isDark),
                        ),
                        if (_currentView == ChatView.chat)
                          _buildUnifiedComposer(isDark),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAtmosphericBackground({required Widget child, required bool isDark}) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101216) : const Color(0xFFF9FAFD),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF1D1724),
                  const Color(0xFF12141A),
                  const Color(0xFF0E121B),
                ]
              : [
                  const Color(0xFFFFF0F4), // Ethereal soft blush pink at top-left
                  const Color(0xFFF8FAFD), // Crisp clean center
                  const Color(0xFFEDF2FE), // Delicate ice-blue at bottom-right
                ],
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
      child: Stack(
        children: [
          // Ambient soft glow orbs
          Positioned(
            top: -60,
            left: -50,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (isDark ? const Color(0xFFBA68C8) : const Color(0xFFFFB6C1)).withValues(alpha: isDark ? 0.10 : 0.22),
              ),
            ),
          ),
          Positioned(
            bottom: 80,
            right: -60,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (isDark ? const Color(0xFF64B5F6) : const Color(0xFFB3C5FF)).withValues(alpha: isDark ? 0.10 : 0.20),
              ),
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: const SizedBox.expand(),
            ),
          ),
          child,
        ],
      ),
    );
  }

  Widget _buildTopBar(bool isDark) {
    if (_currentView == ChatView.history || _currentView == ChatView.settings) {
      return SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E2026) : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
                  ],
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: isDark ? Colors.white : Colors.black),
                  onPressed: () {
                    if (_currentView == ChatView.history) {
                      setState(() => _currentView = ChatView.settings);
                    } else {
                      setState(() => _currentView = ChatView.chat);
                    }
                  },
                ),
              ),
              const SizedBox(width: 14),
              Text(
                _getAppBarTitle(),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: isDark ? Colors.white : const Color(0xFF1B1C20),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Standard Unified Chat Top Bar
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        child: Row(
          children: [
            // Back Arrow & Profile Avatar
            GestureDetector(
              onTap: () {
                if (widget.onBack != null) {
                  widget.onBack!();
                } else {
                  Navigator.of(context).pop();
                }
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: isDark ? Colors.white70 : const Color(0xFF1B1C20),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: isDark ? Colors.white24 : Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: _userPhotoUrl != null && _userPhotoUrl!.isNotEmpty
                          ? Image.network(
                              _userPhotoUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _buildDefaultAvatar(),
                            )
                          : _buildDefaultAvatar(),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            // "PRO" badge pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF321A28) : const Color(0xFFFFEEF3),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? const Color(0xFFFF4D6D).withValues(alpha: 0.3) : const Color(0xFFFFD1DC),
                  width: 1,
                ),
              ),
              child: const Text(
                "PRO",
                style: TextStyle(
                  color: Color(0xFFFF3366),
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            if (_messages.isNotEmpty) ...[
              const SizedBox(width: 10),
              // "New Chat" button to reset/save and return to emergency tools
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E2026) : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
                  ],
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: "New Chat",
                  icon: Icon(Icons.edit_note_rounded, size: 20, color: isDark ? Colors.white70 : Colors.black87),
                  onPressed: _startNewChat,
                ),
              ),
            ],
            const SizedBox(width: 10),
            // Settings button
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E2026) : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.settings_outlined,
                  size: 20,
                  color: isDark ? Colors.white70 : const Color(0xFF1B1C20),
                ),
                onPressed: () => setState(() => _currentView = ChatView.settings),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultAvatar() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF00D2FF), Color(0xFFBA68C8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Text(
          _userName.isNotEmpty ? _userName[0].toUpperCase() : "U",
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
    );
  }

  String _getAppBarTitle() {
    switch (_currentView) {
      case ChatView.history: return "Chat History";
      case ChatView.settings: return "Chat Settings";
      default: return "EMERA AI";
    }
  }

  Widget _buildCurrentView(bool isDark) {
    switch (_currentView) {
      case ChatView.chat:
        return _messages.isEmpty
            ? _buildLandingView(isDark)
            : _buildMessagesList(isDark);
      case ChatView.history:
        return _buildHistoryView(isDark);
      case ChatView.settings:
        return _buildSettingsView(isDark);
    }
  }

  Widget _buildLandingView(bool isDark) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Greeting
          Text(
            "Hi, $_userName!",
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : const Color(0xFF1B1C20),
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Ask Anything, Get Answers Instantly",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white60 : const Color(0xFF8E8E93),
            ),
          ),
          const SizedBox(height: 18),

          // 2. My History Card (fixed height 124, zero overflow)
          _buildHistoryBannerCard(isDark),
          const SizedBox(height: 22),

          // 3. Emergency Tools Section (fixed heights, zero overflow)
          _buildEmergencyToolsGrid(isDark),
          const SizedBox(height: 22),

          // 4. Quick Suggestion Prompts
          _buildQuickPrompts(isDark),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildHistoryBannerCard(bool isDark) {
    return Container(
      width: double.infinity,
      height: 124,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2026) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Halftone mesh pattern on the right
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 140,
              child: CustomPaint(
                painter: HalftoneHistoryMeshPainter(isDark: isDark),
              ),
            ),
            // Card content on the left
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "My History",
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: isDark ? Colors.white : const Color(0xFF1B1C20),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _chatHistory.isEmpty
                        ? "There is no conversation yet"
                        : "${_chatHistory.length} saved conversation${_chatHistory.length > 1 ? 's' : ''}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white60 : const Color(0xFF8E8E93),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () {
                      if (_chatHistory.isNotEmpty) {
                        setState(() => _currentView = ChatView.history);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF5E62), Color(0xFFFF3D57)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF3D57).withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _chatHistory.isEmpty ? "Saved Sessions" : "View →",
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyToolsGrid(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Emergency Tools",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF1B1C20),
              ),
            ),
            TextButton(
              onPressed: () => _showActionToolsSheet(isDark),
              child: const Text(
                "See All",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF8E8E93),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left large card: Injury Scanner (height 212)
            Expanded(
              flex: 1,
              child: GestureDetector(
                onTap: () async {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => InjuryScanPage(cameras: widget.cameras)),
                  );
                  if (result != null && result is Map<String, dynamic>) {
                    final label = result['label'];
                    final confidence = result['confidence'];
                    _messageController.text = "I just scanned my injury. The scanner detected: $label (Confidence: $confidence%). How should I treat this?";
                    _sendMessage();
                  }
                },
                child: Container(
                  height: 212,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E2026) : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF321A28) : const Color(0xFFFDE8ED),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.document_scanner_outlined, color: Color(0xFFFF3366), size: 18),
                      ),
                      const Spacer(),
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFF00D2FF).withValues(alpha: 0.2),
                                const Color(0xFFFF3366).withValues(alpha: 0.2),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Center(
                            child: Icon(Icons.biotech_rounded, size: 36, color: Color(0xFF007AFF)),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        "Injury Scanner",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF1B1C20),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Scan & diagnose with AI",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white60 : const Color(0xFF8E8E93),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Right column: Stacked 2 cards (height 100 each)
            Expanded(
              flex: 1,
              child: Column(
                children: [
                  // Top card: Quick Protocols
                  GestureDetector(
                    onTap: () => _showProtocolsSheet(isDark),
                    child: Container(
                      height: 100,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E2026) : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF281E36) : const Color(0xFFF3E8FF),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.medical_services_outlined, color: Color(0xFF9333EA), size: 16),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "Quick Protocols",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : const Color(0xFF1B1C20),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "CPR, Burns, Choking...",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: isDark ? Colors.white60 : const Color(0xFF8E8E93),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Bottom card: Voice Chat
                  GestureDetector(
                    onTapDown: (_) => HapticFeedback.selectionClick(),
                    onTap: () {
                      _isHolding = false;
                      _startVoiceMode();
                    },
                    onLongPressStart: (_) {
                      HapticFeedback.heavyImpact();
                      _isHolding = true;
                      _startVoiceMode();
                    },
                    onLongPressEnd: (_) {
                      if (_isHolding) {
                        _isHolding = false;
                        _stopRecording();
                      }
                    },
                    onLongPressCancel: () {
                      if (_isHolding) {
                        _isHolding = false;
                        _cancelVoiceRecording();
                      }
                    },
                    child: Container(
                      height: 100,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E2026) : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF321A28) : const Color(0xFFFDE8ED),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.mic_none_rounded, color: Color(0xFFFF3366), size: 16),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "Voice Chat",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : const Color(0xFF1B1C20),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Hands-free AI voice",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: isDark ? Colors.white60 : const Color(0xFF8E8E93),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickPrompts(bool isDark) {
    final prompts = [
      {"icon": "🫀", "label": "Adult CPR Steps", "query": "Step-by-step CPR guide for adults with compression rate."},
      {"icon": "🩹", "label": "Stop Bleeding", "query": "How to stop severe bleeding and apply direct pressure?"},
      {"icon": "🔥", "label": "Burn First Aid", "query": "Immediate first aid treatment for burns."},
      {"icon": "🫁", "label": "Choking Aid", "query": "How to perform the Heimlich maneuver for a choking person?"},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Suggested Inquiries",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF1B1C20),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: prompts.map((p) {
            return GestureDetector(
              onTap: () {
                _messageController.text = p['query']!;
                _sendMessage();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E2026) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(p['icon']!, style: const TextStyle(fontSize: 13)),
                    const SizedBox(width: 6),
                    Text(
                      p['label']!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white70 : const Color(0xFF374151),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  void _startVoiceMode() {
    HapticFeedback.heavyImpact();
    _startRecording();
  }

  void _startNewChat() async {
    await _saveCurrentSession();
    setState(() {
      _messages.clear();
      _messageController.clear();
    });
  }

  void _showActionToolsSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E2026) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              "Emergency Tools & Actions",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF1B1C20),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.document_scanner_outlined, color: Color(0xFF007AFF), size: 20),
              ),
              title: const Text("Injury Scanner", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: const Text("Scan wound or burn with AI camera", style: TextStyle(fontSize: 11, color: Colors.grey)),
              onTap: () async {
                Navigator.pop(ctx);
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => InjuryScanPage(cameras: widget.cameras)),
                );
                if (result != null && result is Map<String, dynamic>) {
                  _messageController.text = "I just scanned my injury (${result['label']}). How should I treat this?";
                  _sendMessage();
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF3366).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.medical_services_outlined, color: Color(0xFFFF3366), size: 20),
              ),
              title: const Text("Quick Protocols", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: const Text("CPR, choking, severe bleeding steps", style: TextStyle(fontSize: 11, color: Colors.grey)),
              onTap: () {
                Navigator.pop(ctx);
                _showProtocolsSheet(isDark);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF9333EA).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.help_outline_rounded, color: Color(0xFF9333EA), size: 20),
              ),
              title: const Text("Suggested Questions", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: const Text("Common first-aid and medical prompts", style: TextStyle(fontSize: 11, color: Colors.grey)),
              onTap: () {
                Navigator.pop(ctx);
                _showSuggestedQuestionsDialog(isDark);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.monitor_heart_rounded, color: Color(0xFF10B981), size: 20),
              ),
              title: const Text("Sync Vitals", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: Text(
                _latestVitals != null ? "Heart rate: ${_latestVitals!['heartRate'] ?? '--'} BPM synced" : "Query latest patient vitals",
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _loadLatestVitals();
                _messageController.text = "Here are my current vitals: ${_latestVitals != null ? 'Heart Rate ${_latestVitals!['heartRate']} BPM, SpO2 ${_latestVitals!['bloodOxygen']}%' : 'Normal'}. Can you review my condition?";
                _sendMessage();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSuggestedQuestionsDialog(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E2026) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              "Suggested Emergency Questions",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF1B1C20),
              ),
            ),
            const SizedBox(height: 16),
            ..._suggestedQuestions.map((q) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.help_outline_rounded, color: Color(0xFF007AFF), size: 20),
              title: Text(q, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
              onTap: () {
                Navigator.pop(ctx);
                _messageController.text = q;
                _sendMessage();
              },
            )),
          ],
        ),
      ),
    );
  }

  void _showProtocolsSheet(bool isDark) {
    final protocols = [
      {"name": "Adult CPR Protocol", "query": "Please provide step-by-step adult CPR instructions with compression rates."},
      {"name": "Choking (Heimlich)", "query": "How do I perform the Heimlich maneuver on someone who is choking?"},
      {"name": "Severe Bleeding Control", "query": "What are the immediate steps to stop severe arterial or deep wound bleeding?"},
      {"name": "2nd & 3rd Degree Burns", "query": "How to give first aid for severe heat or chemical burns?"},
      {"name": "Heatstroke Management", "query": "What are the emergency cooling steps for someone suffering heatstroke?"},
      {"name": "Seizure First Aid", "query": "What should I do and avoid doing when someone is having a seizure?"},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E2026) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              "Quick Emergency Protocols",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF1B1C20),
              ),
            ),
            const SizedBox(height: 16),
            ...protocols.map((p) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF3366).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.emergency_rounded, color: Color(0xFFFF3366), size: 16),
              ),
              title: Text(p['name']!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
              onTap: () {
                Navigator.pop(ctx);
                _messageController.text = p['query']!;
                _sendMessage();
              },
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildMessagesList(bool isDark) {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            physics: const BouncingScrollPhysics(),
            itemCount: _messages.length,
            itemBuilder: (context, index) {
              final msg = _messages[index];
              return _buildMessageBubble(msg, isDark, index);
            },
          ),
        ),
        if (_isTyping)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  const Text("✨", style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 8),
                  Text(
                    "EMERA is thinking...",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }


  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isDark, int index) {
    final bool isMe = msg['isMe'] ?? false;
    final String text = msg['text'] ?? "";
    final String? triage = msg['triage'] is String ? msg['triage'] as String : null;
    final bool isCritical = msg['isCritical'] == true || triage == 'RED';
    final bool isEmergency = !isMe && (isCritical || text.contains("[MERS 999 RED ALERT") || text.contains("RED ALERT:") || text.contains("CALL 999 IMMEDIATELY"));
    final bool isSpeakingThis = _isSpeaking && _speakingMessageText == text;

    final timeRaw = msg['time'];
    final DateTime? time = timeRaw is String 
        ? DateTime.tryParse(timeRaw) 
        : (timeRaw is DateTime ? timeRaw : null);
    final String timeStr = time != null 
        ? "${time.hour > 12 ? time.hour - 12 : (time.hour == 0 ? 12 : time.hour)}:${time.minute.toString().padLeft(2, '0')} ${time.hour >= 12 ? 'PM' : 'AM'}" 
        : "";

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMe) ...[
                GestureDetector(
                  onTap: () {
                    if (isSpeakingThis) {
                      _stopSpeaking();
                    } else {
                      _speak(text);
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 8, bottom: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSpeakingThis 
                          ? Colors.green.withValues(alpha: 0.1) 
                          : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[200]),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isSpeakingThis ? Icons.volume_up_rounded : Icons.volume_up_outlined, 
                      color: isSpeakingThis ? Colors.green : (isDark ? Colors.white60 : Colors.black54), 
                      size: 16,
                    ),
                  ),
                ),
              ],
              Flexible(
                child: isEmergency 
                  ? _buildEmergencyResponseCard(text, isDark)
                  : Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                      decoration: BoxDecoration(
                        color: isMe 
                            ? (isDark ? AppColors.medicalBlue.withValues(alpha: 0.85) : Colors.black) 
                            : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[100]),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(20),
                          topRight: const Radius.circular(20),
                          bottomLeft: Radius.circular(isMe ? 20 : 4),
                          bottomRight: Radius.circular(isMe ? 4 : 20),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!isMe && triage != null && triage.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: triage == 'YELLOW'
                                    ? Colors.amber.withValues(alpha: 0.15)
                                    : Colors.green.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: triage == 'YELLOW' ? Colors.amber : Colors.green,
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    triage == 'YELLOW' ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
                                    size: 11,
                                    color: triage == 'YELLOW' ? Colors.amber[800] : Colors.green[700],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    triage == 'YELLOW' ? "TRIAGE: YELLOW (URGENT)" : "TRIAGE: GREEN (STABLE)",
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                      color: triage == 'YELLOW' ? Colors.amber[800] : Colors.green[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Text(
                            text,
                            style: TextStyle(
                              color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black87), 
                              fontSize: 15, 
                              height: 1.4, 
                              fontWeight: isMe ? FontWeight.w500 : FontWeight.normal
                            ),
                          ),
                        ],
                      ),
                    ),
              ),
            ],
          ),
          if (timeStr.isNotEmpty && !isEmergency)
            Padding(
              padding: EdgeInsets.only(left: isMe ? 0 : 44, right: isMe ? 4 : 0, bottom: 12),
              child: Text(
                timeStr,
                style: TextStyle(
                  fontSize: 10,
                  color: isDark ? Colors.white38 : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmergencyResponseCard(String text, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.red.withValues(alpha: 0.2), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                  child: const Icon(Icons.emergency_rounded, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    "EMERGENCY ADVISORY (TRIAGE: RED)",
                    style: TextStyle(color: Colors.red, fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(text, style: const TextStyle(fontSize: 15, height: 1.5, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: ElevatedButton.icon(
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: '999')),
              icon: const Icon(Icons.call, size: 18),
              label: const Text("CALL 999 NOW", style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryView(bool isDark) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("PAST INTERACTIONS", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2)),
          const SizedBox(height: 16),
          if (_isLoadingHistory)
            const Center(child: CircularProgressIndicator())
          else if (_chatHistory.isEmpty)
            const Center(child: Padding(padding: EdgeInsets.only(top: 40), child: Text("No history available", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))))
          else
            Column(
              children: _chatHistory.map((session) {
                final date = DateTime.parse(session['timestamp']);
                final dateStr = "${date.day}/${date.month} ${date.hour}:${date.minute}";
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GestureDetector(
                    onTap: () => _showChatSessionDetails(context, session),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: AppStyles.softShadow),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.03),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.auto_awesome, color: Colors.black54, size: 18),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(session['preview'], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text("${(session['messages'] as List).length} messages • $dateStr", style: const TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                          IconButton(icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20), onPressed: () => _deleteSession(session['id'])),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  void _loadActiveSession(Map<String, dynamic> session) {
    setState(() {
      _messages.clear();
      for (final m in session['messages']) {
        _messages.add({
          'text': m['text'],
          'isMe': m['isMe'],
          'time': m['time'] is String ? DateTime.parse(m['time']) : m['time'],
        });
      }
      _currentView = ChatView.chat;
    });
    _scrollToBottom();
  }

  void _showChatSessionDetails(BuildContext context, Map<String, dynamic> session) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final messages = session['messages'] as List;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: EdgeInsets.zero,
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome, color: isDark ? Colors.white70 : Colors.black54),
                    const SizedBox(width: 12),
                    Text(
                      "Chat Session",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _loadActiveSession(session);
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text("RESUME", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.close, color: isDark ? Colors.white70 : Colors.black87),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    return _buildMessageBubble({'text': msg['text'], 'isMe': msg['isMe']}, isDark, index);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showByokDialog(bool isDark) {
    final controller = TextEditingController(text: _customApiKey);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.key_rounded, color: Colors.amber),
            SizedBox(width: 10),
            Text("Personal Gemini API Key", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Optional: Enter your personal Google AI Studio API key to bypass daily server rate limits at \$0 cost.",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: "Paste AIzaSy... key here",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () => controller.clear(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () => launchUrl(Uri.parse("https://aistudio.google.com/app/apikey")),
              child: const Text(
                "💡 Get a free API Key from Google AI Studio",
                style: TextStyle(fontSize: 11, color: Colors.blue, decoration: TextDecoration.underline),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.medicalBlue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(ctx);
              final newKey = controller.text.trim();
              await AiConfigService().setCustomApiKey(newKey);
              if (!mounted) return;
              setState(() {
                _customApiKey = newKey;
              });
              nav.pop();
              messenger.showSnackBar(
                SnackBar(content: Text(newKey.isNotEmpty ? "Personal API Key saved!" : "Personal API Key cleared.")),
              );
            },
            child: const Text("Save Key", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminControlCenter(bool isDark) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: AiConfigService().streamSettings(),
      builder: (context, snapshot) {
        int currentLimit = 10;
        int totalRequests = 0;
        String serverApiKey = "";
        String activeModelName = "gemini-3.1-flash-lite";

        if (snapshot.hasData && snapshot.data?.data() != null) {
          final data = snapshot.data!.data()!;
          currentLimit = data['global_daily_limit'] ?? 10;
          totalRequests = data['total_requests_today'] ?? 0;
          serverApiKey = data['server_api_key'] ?? "";
          activeModelName = data['active_model_name'] ?? "gemini-3.1-flash-lite";
        }

        final apiKeyController = TextEditingController(text: serverApiKey);
        final modelController = TextEditingController(text: activeModelName);

        return _buildSettingsSection("ADMIN LOAD & REMOTE CONFIG CENTER", [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.insights_rounded, color: Colors.purple, size: 20),
                        SizedBox(width: 8),
                        Text("Live Server AI Load Today", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Colors.purple.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                      child: Text("$totalRequests requests", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.purple, fontSize: 12)),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Global User Daily Limit:", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    Text("$currentLimit calls/day", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 13)),
                  ],
                ),
                Slider(
                  value: currentLimit.toDouble().clamp(1.0, 50.0),
                  min: 1.0,
                  max: 50.0,
                  divisions: 49,
                  label: "$currentLimit",
                  activeColor: Colors.purple,
                  onChanged: (val) {
                    AiConfigService().setGlobalDailyLimit(val.round());
                  },
                ),
                const Text("Throttles normal users when they reach this limit. Admins & BYOK keys bypass this limit.", style: TextStyle(fontSize: 10, color: Colors.grey)),
                const Divider(height: 24),
                const Text("REMOTE SERVER API KEY & MODEL CONFIG", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.purple)),
                const SizedBox(height: 10),
                TextField(
                  controller: apiKeyController,
                  decoration: InputDecoration(
                    labelText: "Server Fallback API Key (Optional)",
                    hintText: "AIzaSy...",
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: modelController,
                  decoration: InputDecoration(
                    labelText: "Active Model Identifier",
                    hintText: "gemini-3.1-flash-lite",
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.refresh_rounded, size: 14),
                      label: const Text("Reset Requests", style: TextStyle(fontSize: 11)),
                      onPressed: () {
                        AiConfigService().resetTotalRequestsToday();
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Total AI request counter reset!")));
                      },
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      icon: const Icon(Icons.cloud_upload_rounded, size: 16, color: Colors.white),
                      label: const Text("Save Remote Config", style: TextStyle(color: Colors.white, fontSize: 12)),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await AiConfigService().setServerRemoteConfig(
                          apiKey: apiKeyController.text,
                          modelName: modelController.text,
                        );
                        messenger.showSnackBar(const SnackBar(content: Text("Remote Server API Key & Model saved!")));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ]);
      },
    );
  }

  Widget _buildSettingsView(bool isDark) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSettingsSection("AI ENGINE & KNOWLEDGE", [
            SwitchListTile(
              secondary: Container(
                padding: const EdgeInsets.all(8), 
                decoration: BoxDecoration(
                  color: Colors.purple.withValues(alpha: 0.1), 
                  shape: BoxShape.circle,
                ), 
                child: const Icon(Icons.psychology_outlined, size: 18, color: Colors.purple),
              ),
              title: const Text("Knowledge Base (RAG)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: const Text(
                "Uses internal first-aid database with Gemini 3.1 Flash-Lite fallback.",
                style: TextStyle(fontSize: 11),
              ),
              value: _useRAG,
              onChanged: _toggleRAG,
              activeThumbColor: Colors.purple,
            ),
            _buildSettingsTile(
              icon: Icons.key_rounded,
              title: "Personal Gemini API Key (BYOK)",
              subtitle: _customApiKey.isNotEmpty ? "Configured (Custom Key Active)" : "Optional: Bypass daily server limits at \$0 cost",
              onTap: () => _showByokDialog(isDark),
            ),
          ]),
          if (_isAdmin) _buildAdminControlCenter(isDark),
          _buildSettingsSection("AI & VOICE", [
            _buildSettingsTile(icon: Icons.record_voice_over_rounded, title: "Voice Persona", subtitle: _selectedPersona, onTap: () => _showPersonaSelector(isDark)),
            _buildSettingsTile(icon: Icons.translate_rounded, title: "Response Language", subtitle: _selectedLanguage, onTap: _showLanguageSelection),
            _buildSettingsTile(icon: Icons.graphic_eq_rounded, title: "Voice Animation", subtitle: _visualizerStyle, onTap: () => _showVisualizerSelector(isDark)),
          ]),
          _buildSettingsSection("PRIVACY & HISTORY", [
            _buildSettingsTile(icon: Icons.history_rounded, title: "Chat History", subtitle: "View previous EMERA conversations", onTap: () => setState(() => _currentView = ChatView.history)),
            _buildSettingsTile(icon: Icons.delete_sweep_rounded, title: "Clear Chat History", titleColor: AppColors.danger, onTap: () => _confirmClearHistory()),
          ]),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSettingsSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2)),
        const SizedBox(height: 12),
        Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: AppStyles.softShadow), child: Column(children: children)),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildSettingsTile({required IconData icon, required String title, String? subtitle, VoidCallback? onTap, Color? titleColor, Widget? trailing}) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.03),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: Colors.black87),
      ),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: titleColor)),
      subtitle: subtitle != null ? Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey)) : null,
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, size: 18, color: Colors.grey),
    );
  }

  void _showPersonaSelector(bool isDark) {
    final personas = ["Aria (Warm)", "Jenny (Direct)", "Guy (Pro)", "Eric (Direct)"];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MainCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: "Voice Persona", padding: EdgeInsets.zero),
            const SizedBox(height: 20),
            ...personas.map((p) => ListTile(
              onTap: () {
                _savePersona(p);
                Navigator.pop(ctx);
              },
              leading: Icon(p.contains("Guy") || p.contains("Eric") ? Icons.face_6_rounded : Icons.face_3_rounded),
              title: Text(p, style: const TextStyle(fontWeight: FontWeight.bold)),
              trailing: _selectedPersona == p ? const Icon(Icons.check_circle, color: AppColors.neonLime) : null,
            )),
          ],
        ),
      ),
    );
  }

  void _showVisualizerSelector(bool isDark) {
    final styles = ["Bar", "Wave", "AI Gaze", "Blob", "Circle", "Ripple", "Particle", "Line"];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MainCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: "Animation Style", padding: EdgeInsets.zero),
            const SizedBox(height: 20),
            SizedBox(
              height: 100,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: styles.length,
                itemBuilder: (context, index) {
                  final s = styles[index];
                  final isSelected = _visualizerStyle == s;
                  return GestureDetector(
                    onTap: () {
                      _saveStyle(s);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 100,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.black : Colors.black.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Text(s, style: TextStyle(color: isSelected ? Colors.white : Colors.black, fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmClearHistory() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Clear History?"),
        content: const Text("This will permanently delete all past EMERA conversations."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CANCEL")),
          TextButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('emera_chat_sessions');
              setState(() => _chatHistory = []);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text("CLEAR", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildUnifiedComposer(bool isDark) {
    if (_isListening) {
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E2026) : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: Colors.red.withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.red.withValues(alpha: 0.1),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // Cancel recording (Close icon)
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.redAccent, size: 22),
                onPressed: _cancelVoiceRecording,
                tooltip: "Cancel",
              ),
              const SizedBox(width: 4),
              // Pulsing Red Recording Indicator
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                "00:${_recordSeconds.toString().padLeft(2, '0')}",
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.red),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  "Listening... Speak now",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // Send / Stop button
              GestureDetector(
                onTap: _stopRecording,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF5E62), Color(0xFFFF3D57)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF3D57).withValues(alpha: 0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 20),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E2026) : Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            // Plus button for emergency actions
            IconButton(
              icon: Icon(Icons.add, size: 22, color: isDark ? Colors.white70 : const Color(0xFF6B7280)),
              onPressed: () => _showActionToolsSheet(isDark),
            ),
            // Text input
            Expanded(
              child: TextField(
                controller: _messageController,
                maxLines: 4,
                minLines: 1,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.white : const Color(0xFF1B1C20),
                ),
                decoration: InputDecoration(
                  hintText: "Write your message",
                  hintStyle: TextStyle(
                    color: isDark ? Colors.white38 : const Color(0xFF9CA3AF),
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onSubmitted: (_) {
                  if (_messageController.text.trim().isNotEmpty) {
                    _sendMessage();
                  }
                },
              ),
            ),
            // Camera icon for injury scanning
            IconButton(
              icon: Icon(Icons.camera_alt_outlined, size: 20, color: isDark ? Colors.white70 : const Color(0xFF6B7280)),
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => InjuryScanPage(cameras: widget.cameras)),
                );
                if (result != null && result is Map<String, dynamic>) {
                  _messageController.text = "I just scanned my injury (${result['label']}). How should I treat this?";
                  _sendMessage();
                }
              },
            ),
            const SizedBox(width: 4),
            // Dynamic Coral-Red Mic / Send Button
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _messageController,
              builder: (context, value, child) {
                final bool hasText = value.text.trim().isNotEmpty;
                return GestureDetector(
                  onTapDown: (_) => HapticFeedback.selectionClick(),
                  onTap: () {
                    if (hasText) {
                      _sendMessage();
                    } else {
                      _isHolding = false;
                      _startVoiceMode();
                    }
                  },
                  onLongPressStart: (_) {
                    if (!hasText) {
                      HapticFeedback.heavyImpact();
                      _isHolding = true;
                      _startVoiceMode();
                    }
                  },
                  onLongPressEnd: (_) {
                    if (!hasText && _isHolding) {
                      _isHolding = false;
                      _stopRecording();
                    }
                  },
                  onLongPressCancel: () {
                    if (!hasText && _isHolding) {
                      _isHolding = false;
                      _cancelVoiceRecording();
                    }
                  },
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF5E62), Color(0xFFFF3D57)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF3D57).withValues(alpha: 0.4),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        hasText ? Icons.arrow_upward_rounded : Icons.mic_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }



  void _showLanguageSelection() {
    final languages = ["Auto", "English", "Malay", "Chinese", "Cantonese"];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MainCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SectionHeader(title: "Input Language", padding: EdgeInsets.zero),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: languages.map((lang) {
                final isSelected = _selectedLanguage == lang;
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedLanguage = lang);
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.black.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isSelected ? Colors.black : Colors.transparent),
                    ),
                    child: Text(lang, style: TextStyle(color: isSelected ? Colors.black : null, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// CUSTOM PAINTERS FOR REFERENCE DESIGN LANGUAGE
// ==========================================

class DottedSphereVisualizerPainter extends CustomPainter {
  final double amplitude; // 0.0 to 1.0
  final double rotation;  // 0.0 to 2*pi
  final bool isDark;

  DottedSphereVisualizerPainter({
    required this.amplitude,
    required this.rotation,
    this.isDark = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.40;
    final radius = baseRadius * (1.0 + (amplitude * 0.16).clamp(0.0, 0.25));

    final paint = Paint()..style = PaintingStyle.fill;

    // Ambient radial glow behind the sphere
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF00D2FF).withValues(alpha: (0.18 + amplitude * 0.15).clamp(0.0, 0.5)),
          const Color(0xFF9333EA).withValues(alpha: (0.12 + amplitude * 0.12).clamp(0.0, 0.4)),
          Colors.transparent,
        ],
        stops: const [0.0, 0.6, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.35));
    canvas.drawCircle(center, radius * 1.35, glowPaint);

    // Latitude rings for 3D dotted sphere
    const int latCount = 28;
    for (int lat = 0; lat <= latCount; lat++) {
      final double theta = -math.pi / 2 + math.pi * (lat / latCount);
      final double rRing = radius * math.cos(theta);
      final double y = center.dy + radius * math.sin(theta);

      final int pointsInRing = (math.cos(theta).abs() * 52).round().clamp(6, 52);
      for (int i = 0; i < pointsInRing; i++) {
        final double phi = 2 * math.pi * (i / pointsInRing) + rotation;
        final double x = center.dx + rRing * math.sin(phi);
        final double z = rRing * math.cos(phi);

        // Render front-facing dots with depth sorting
        if (z > -radius * 0.25) {
          final double depthNorm = ((z / radius) + 1.0) / 2.0; // 0 to 1
          final double dotRadius = (1.1 + depthNorm * 2.5) * (1.0 + amplitude * 0.25);

          // Color gradient matching image: Cyan (left/bottom) -> Purple (mid) -> Magenta/Pink (top/right)
          final double xNorm = ((x - center.dx) / radius + 1.0) / 2.0;

          Color dotColor;
          if (xNorm < 0.45) {
            final t = (xNorm / 0.45).clamp(0.0, 1.0);
            dotColor = Color.lerp(const Color(0xFF00D2FF), const Color(0xFF8B5CF6), t)!;
          } else {
            final t = ((xNorm - 0.45) / 0.55).clamp(0.0, 1.0);
            dotColor = Color.lerp(const Color(0xFF8B5CF6), const Color(0xFFFF2D55), t)!;
          }

          paint.color = dotColor.withValues(alpha: (0.35 + depthNorm * 0.65).clamp(0.0, 1.0));
          canvas.drawCircle(Offset(x, y), dotRadius, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant DottedSphereVisualizerPainter oldDelegate) {
    return oldDelegate.amplitude != amplitude || oldDelegate.rotation != rotation;
  }
}

class HalftoneHistoryMeshPainter extends CustomPainter {
  final bool isDark;

  HalftoneHistoryMeshPainter({this.isDark = false});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final center = Offset(size.width * 0.75, size.height * 0.5);
    const int rows = 12;
    const int cols = 15;
    const double spacing = 7.0;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final double x = size.width - (cols - c) * spacing;
        final double y = (r - rows / 2) * spacing + center.dy;

        final double dist = (Offset(x, y) - center).distance;
        final double maxDist = size.height * 0.7;
        if (dist < maxDist) {
          final double falloff = (1.0 - (dist / maxDist)).clamp(0.0, 1.0);
          final double dotRadius = 0.8 + falloff * 2.6;

          // Gradient from cyan at bottom to vibrant purple at top
          final double t = (r / rows).clamp(0.0, 1.0);
          final Color dotColor = Color.lerp(const Color(0xFF9333EA), const Color(0xFF00D2FF), t)!;

          paint.color = dotColor.withValues(alpha: (falloff * (isDark ? 0.7 : 0.85)).clamp(0.0, 1.0));
          canvas.drawCircle(Offset(x, y), dotRadius, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AudioWaveformPainter extends CustomPainter {
  final double amplitude;
  final bool isDark;

  AudioWaveformPainter({required this.amplitude, this.isDark = false});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (isDark ? Colors.white70 : const Color(0xFFE5E7EB))
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.5;

    const int barCount = 13;
    final double spacing = size.width / (barCount - 1);
    final double midIndex = (barCount - 1) / 2.0;

    for (int i = 0; i < barCount; i++) {
      final double distFromCenter = (i - midIndex).abs() / midIndex;
      final double bellCurve = math.cos(distFromCenter * math.pi / 2);
      final double barHeight = (6.0 + (amplitude * 24.0) * bellCurve).clamp(5.0, size.height);

      final double x = i * spacing;
      final double y1 = (size.height - barHeight) / 2;
      final double y2 = y1 + barHeight;

      canvas.drawLine(Offset(x, y1), Offset(x, y2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant AudioWaveformPainter oldDelegate) {
    return oldDelegate.amplitude != amplitude;
  }
}
