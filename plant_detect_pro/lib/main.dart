import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tts/flutter_tts.dart';

// ---------------------------------------------------------------------
// IMPORTANT: point this at your FastAPI backend.
//  - Android emulator  -> http://10.0.2.2:8000
//  - iOS simulator      -> http://127.0.0.1:8000
//  - Physical phone     -> http://<your-computer's-LAN-IP>:8000
//    (find it with `ipconfig` on Windows, look for IPv4 Address,
//     make sure phone + computer are on the same Wi-Fi network,
//     and that Windows Firewall allows inbound on port 8000)
// ---------------------------------------------------------------------
const String kApiBaseUrl = "https://plant-detect-pro-3.onrender.com";

// ---------------------------------------------------------------------
// LANGUAGE SUPPORT
// Add/remove languages here. 'code' is used both for the MyMemory
// translation API (langpair=en|code) and, via kTtsLocale below, for the
// on-device text-to-speech engine.
// ---------------------------------------------------------------------
const List<Map<String, String>> kLanguages = [
  {'code': 'en', 'label': 'English'},
  {'code': 'hi', 'label': 'हिंदी'},
  {'code': 'kn', 'label': 'ಕನ್ನಡ'},
  {'code': 'ta', 'label': 'தமிழ்'},
  {'code': 'te', 'label': 'తెలుగు'},
  {'code': 'mr', 'label': 'मराठी'},
  {'code': 'bn', 'label': 'বাংলা'},
  {'code': 'gu', 'label': 'ગુજરાતી'},
  {'code': 'pa', 'label': 'ਪੰਜਾਬੀ'},
];

const Map<String, String> kTtsLocale = {
  'en': 'en-US',
  'hi': 'hi-IN',
  'kn': 'kn-IN',
  'ta': 'ta-IN',
  'te': 'te-IN',
  'mr': 'mr-IN',
  'bn': 'bn-IN',
  'gu': 'gu-IN',
  'pa': 'pa-IN',
};

// Static UI labels translated by hand so the app shell itself (buttons,
// section headers) isn't stuck in English while the diagnosis is
// translated. Keys must match across every language map below.
const Map<String, Map<String, String>> kStrings = {
  'en': {
    'subtitle': 'Expert AI Diagnosis (Data Saved)',
    'openCamera': 'Open Real-time Camera',
    'uploadGallery': 'Or upload from gallery',
    'runDiagnosis': 'Run AI Diagnosis',
    'analyzing': 'Analyzing...',
    'diagnosis': 'DIAGNOSIS',
    'treatment': 'TREATMENT',
    'listen': 'Listen to result',
    'stop': 'Stop',
    'translating': 'Translating...',
    'clearHistory': 'Clear History',
    'clearCurrent': 'Clear this result',
    'confidence': 'Confidence',
    'language': 'Language',
    'history': 'History',
    'noHistory': 'No past diagnoses yet.',
  },
  'hi': {
    'subtitle': 'विशेषज्ञ एआई निदान (डेटा सुरक्षित)',
    'openCamera': 'कैमरा खोलें',
    'uploadGallery': 'या गैलरी से चुनें',
    'runDiagnosis': 'जांच करें',
    'analyzing': 'जांच हो रही है...',
    'diagnosis': 'बीमारी',
    'treatment': 'उपचार',
    'listen': 'सुनें',
    'stop': 'रोकें',
    'translating': 'अनुवाद हो रहा है...',
    'clearHistory': 'इतिहास साफ़ करें',
    'clearCurrent': 'इस परिणाम को हटाएँ',
    'confidence': 'विश्वास',
    'language': 'भाषा',
    'history': 'इतिहास',
    'noHistory': 'अभी तक कोई पिछला निदान नहीं है।',
  },
  'kn': {
    'subtitle': 'ತಜ್ಞ ಎಐ ರೋಗನಿರ್ಣಯ (ಡೇಟಾ ಉಳಿಸಲಾಗಿದೆ)',
    'openCamera': 'ಕ್ಯಾಮೆರಾ ತೆರೆಯಿರಿ',
    'uploadGallery': 'ಅಥವಾ ಗ್ಯಾಲರಿಯಿಂದ ಆಯ್ಕೆಮಾಡಿ',
    'runDiagnosis': 'ರೋಗನಿರ್ಣಯ ಮಾಡಿ',
    'analyzing': 'ಪರಿಶೀಲಿಸಲಾಗುತ್ತಿದೆ...',
    'diagnosis': 'ರೋಗ',
    'treatment': 'ಚಿಕಿತ್ಸೆ',
    'listen': 'ಕೇಳಿ',
    'stop': 'ನಿಲ್ಲಿಸಿ',
    'translating': 'ಅನುವಾದಿಸಲಾಗುತ್ತಿದೆ...',
    'clearHistory': 'ಇತಿಹಾಸ ಅಳಿಸಿ',
    'clearCurrent': 'ಈ ಫಲಿತಾಂಶವನ್ನು ತೆಗೆದುಹಾಕಿ',
    'confidence': 'ವಿಶ್ವಾಸ',
    'language': 'ಭಾಷೆ',
    'history': 'ಇತಿಹಾಸ',
    'noHistory': 'ಇನ್ನೂ ಯಾವುದೇ ಹಿಂದಿನ ರೋಗನಿರ್ಣಯವಿಲ್ಲ.',
  },
  'ta': {
    'subtitle': 'நிபுணர் AI கண்டறிதல் (தரவு சேமிக்கப்பட்டது)',
    'openCamera': 'கேமராவைத் திற',
    'uploadGallery': 'அல்லது கேலரியிலிருந்து தேர்வு செய்க',
    'runDiagnosis': 'கண்டறிதலை இயக்கு',
    'analyzing': 'பகுப்பாய்வு செய்யப்படுகிறது...',
    'diagnosis': 'நோய்',
    'treatment': 'சிகிச்சை',
    'listen': 'கேளுங்கள்',
    'stop': 'நிறுத்து',
    'translating': 'மொழிபெயர்க்கப்படுகிறது...',
    'clearHistory': 'வரலாற்றை அழி',
    'clearCurrent': 'இந்த முடிவை அழி',
    'confidence': 'நம்பகத்தன்மை',
    'language': 'மொழி',
    'history': 'வரலாறு',
    'noHistory': 'இதுவரை கண்டறியப்பட்ட வரலாறு இல்லை.',
  },
  'te': {
    'subtitle': 'నిపుణుల AI నిర్ధారణ (డేటా సేవ్ చేయబడింది)',
    'openCamera': 'కెమెరా తెరవండి',
    'uploadGallery': 'లేదా గ్యాలరీ నుండి ఎంచుకోండి',
    'runDiagnosis': 'నిర్ధారణ చేయండి',
    'analyzing': 'విశ్లేషిస్తోంది...',
    'diagnosis': 'వ్యాధి',
    'treatment': 'చికిత్స',
    'listen': 'వినండి',
    'stop': 'ఆపు',
    'translating': 'అనువదిస్తోంది...',
    'clearHistory': 'చరిత్రను తొలగించు',
    'clearCurrent': 'ఈ ఫలితాన్ని తొలగించండి',
    'confidence': 'నమ్మకం',
    'language': 'భాష',
    'history': 'చరిత్ర',
    'noHistory': 'ఇంకా గత నిర్ధారణలు లేవు.',
  },
  'mr': {
    'subtitle': 'तज्ज्ञ एआय निदान (डेटा जतन केला)',
    'openCamera': 'कॅमेरा उघडा',
    'uploadGallery': 'किंवा गॅलरीतून निवडा',
    'runDiagnosis': 'निदान करा',
    'analyzing': 'तपासणी सुरू आहे...',
    'diagnosis': 'रोग',
    'treatment': 'उपचार',
    'listen': 'ऐका',
    'stop': 'थांबवा',
    'translating': 'भाषांतर होत आहे...',
    'clearHistory': 'इतिहास साफ करा',
    'clearCurrent': 'हा निकाल काढा',
    'confidence': 'विश्वास',
    'language': 'भाषा',
    'history': 'इतिहास',
    'noHistory': 'अद्याप कोणतेही मागील निदान नाही.',
  },
  'bn': {
    'subtitle': 'বিশেষজ্ঞ এআই নির্ণয় (ডেটা সংরক্ষিত)',
    'openCamera': 'ক্যামেরা খুলুন',
    'uploadGallery': 'অথবা গ্যালারি থেকে বেছে নিন',
    'runDiagnosis': 'নির্ণয় করুন',
    'analyzing': 'বিশ্লেষণ চলছে...',
    'diagnosis': 'রোগ',
    'treatment': 'চিকিৎসা',
    'listen': 'শুনুন',
    'stop': 'থামুন',
    'translating': 'অনুবাদ হচ্ছে...',
    'clearHistory': 'ইতিহাস মুছুন',
    'clearCurrent': 'এই ফলাফলটি সরান',
    'confidence': 'আস্থা',
    'language': 'ভাষা',
    'history': 'ইতিহাস',
    'noHistory': 'এখনও কোনো পূর্ববর্তী নির্ণয় নেই।',
  },
  'gu': {
    'subtitle': 'નિષ્ણાત AI નિદાન (ડેટા સાચવ્યો)',
    'openCamera': 'કેમેરો ખોલો',
    'uploadGallery': 'અથવા ગેલેરીમાંથી પસંદ કરો',
    'runDiagnosis': 'નિદાન કરો',
    'analyzing': 'વિશ્લેષણ થઈ રહ્યું છે...',
    'diagnosis': 'રોગ',
    'treatment': 'સારવાર',
    'listen': 'સાંભળો',
    'stop': 'બંધ કરો',
    'translating': 'અનુવાદ થઈ રહ્યું છે...',
    'clearHistory': 'ઇતિહાસ સાફ કરો',
    'clearCurrent': 'આ પરિણામ દૂર કરો',
    'confidence': 'વિશ્વાસ',
    'language': 'ભાષા',
    'history': 'ઇતિહાસ',
    'noHistory': 'હજુ સુધી કોઈ ભૂતકાળનું નિદાન નથી.',
  },
  'pa': {
    'subtitle': 'ਮਾਹਰ AI ਨਿਦਾਨ (ਡਾਟਾ ਸੁਰੱਖਿਅਤ)',
    'openCamera': 'ਕੈਮਰਾ ਖੋਲ੍ਹੋ',
    'uploadGallery': 'ਜਾਂ ਗੈਲਰੀ ਤੋਂ ਚੁਣੋ',
    'runDiagnosis': 'ਨਿਦਾਨ ਕਰੋ',
    'analyzing': 'ਜਾਂਚ ਹੋ ਰਹੀ ਹੈ...',
    'diagnosis': 'ਬਿਮਾਰੀ',
    'treatment': 'ਇਲਾਜ',
    'listen': 'ਸੁਣੋ',
    'stop': 'ਰੋਕੋ',
    'translating': 'ਅਨੁਵਾਦ ਹੋ ਰਿਹਾ ਹੈ...',
    'clearHistory': 'ਇਤਿਹਾਸ ਸਾਫ਼ ਕਰੋ',
    'clearCurrent': 'ਇਹ ਨਤੀਜਾ ਹਟਾਓ',
    'confidence': 'ਭਰੋਸਾ',
    'language': 'ਭਾਸ਼ਾ',
    'history': 'ਇਤਿਹਾਸ',
    'noHistory': 'ਹਾਲੇ ਤੱਕ ਕੋਈ ਪਿਛਲਾ ਨਿਦਾਨ ਨਹੀਂ ਹੈ।',
  },
};

void main() {
  runApp(const PlantDetectApp());
}

class PlantDetectApp extends StatelessWidget {
  const PlantDetectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Plant Detect Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF131314),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF16A34A), // green-600
        ),
      ),
      home: const HomePage(),
    );
  }
}

class DiagnosisResult {
  final String name;
  final String condition;
  final String confidence;
  final String treatment;
  // Language the backend wrote the text in ('en' if backend didn't say).
  final String lang;

  DiagnosisResult({
    required this.name,
    required this.condition,
    required this.confidence,
    required this.treatment,
    this.lang = 'en',
  });

  factory DiagnosisResult.fromJson(Map<String, dynamic> json) {
    return DiagnosisResult(
      name: json['name']?.toString() ?? 'Unknown',
      condition: json['condition']?.toString() ?? 'Unknown',
      confidence: json['confidence']?.toString() ?? '0%',
      treatment: json['treatment']?.toString() ?? '',
      lang: json['lang']?.toString() ?? 'en',
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'condition': condition,
        'confidence': confidence,
        'treatment': treatment,
        'lang': lang,
      };
}

// One saved past scan: when it happened, the photo used, and the result.
class HistoryEntry {
  final int timestamp;
  final String imagePath;
  final DiagnosisResult result;

  HistoryEntry({
    required this.timestamp,
    required this.imagePath,
    required this.result,
  });

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp,
        'imagePath': imagePath,
        'result': result.toJson(),
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
        timestamp: json['timestamp'] as int? ?? 0,
        imagePath: json['imagePath']?.toString() ?? '',
        result: DiagnosisResult.fromJson(
            (json['result'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  File? _imageFile;
  DiagnosisResult? _result;
  bool _isAnalyzing = false;
  final ImagePicker _picker = ImagePicker();

  // --- Language + translation state -----------------------------------
  String _langCode = 'en';
  String? _translatedCondition;
  String? _translatedTreatment;
  bool _isTranslating = false;
  final Map<String, String> _translationCache = {};

  // --- Text-to-speech state ---------------------------------------------
  final FlutterTts _tts = FlutterTts();
  bool _isSpeaking = false;

  // --- Scan history state -------------------------------------------------
  List<HistoryEntry> _history = [];
  static const int _kMaxHistory = 20;

  static const _kResultKey = 'last_plant_result';
  static const _kImagePathKey = 'last_plant_image_path';
  static const _kLangKey = 'selected_lang';
  static const _kHistoryKey = 'diagnosis_history';
  static const _kAutoSpeakKey = 'auto_speak';

  // Voice reads the result out automatically after each diagnosis.
  bool _autoSpeak = true;

  Map<String, String> get _t => kStrings[_langCode] ?? kStrings['en']!;
  String get _displayCondition =>
      _translatedCondition ?? _result?.condition ?? '';
  String get _displayTreatment =>
      _translatedTreatment ?? _result?.treatment ?? '';

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadSaved();
    _loadHistory();
  }

  void _initTts() {
    _tts.setStartHandler(() {
      if (mounted) setState(() => _isSpeaking = true);
    });
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    _tts.setErrorHandler((_) {
      if (mounted) setState(() => _isSpeaking = false);
    });
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final savedResult = prefs.getString(_kResultKey);
    final savedImagePath = prefs.getString(_kImagePathKey);
    final savedLang = prefs.getString(_kLangKey);
    final savedAuto = prefs.getBool(_kAutoSpeakKey);
    if (savedAuto != null) setState(() => _autoSpeak = savedAuto);

    if (savedLang != null && kStrings.containsKey(savedLang)) {
      setState(() => _langCode = savedLang);
    }
    if (savedResult != null) {
      setState(() {
        _result = DiagnosisResult.fromJson(jsonDecode(savedResult));
      });
    }
    if (savedImagePath != null && File(savedImagePath).existsSync()) {
      setState(() {
        _imageFile = File(savedImagePath);
      });
    }
    // If a saved diagnosis exists and the saved language isn't English,
    // (re)translate it for display.
    await _translateCurrentResult();
  }

  Future<void> _toggleAutoSpeak() async {
    final next = !_autoSpeak;
    setState(() => _autoSpeak = next);
    if (!next && _isSpeaking) {
      await _tts.stop();
      setState(() => _isSpeaking = false);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoSpeakKey, next);
  }

  Future<void> _saveResult(DiagnosisResult result) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kResultKey, jsonEncode(result.toJson()));
  }

  Future<void> _saveImagePath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kImagePathKey, path);
  }

  // -----------------------------------------------------------------
  // SCAN HISTORY
  // -----------------------------------------------------------------
  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kHistoryKey);
    if (raw == null) return;
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => HistoryEntry.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
      if (mounted) setState(() => _history = list);
    } catch (_) {
      // Corrupt/old data format — ignore rather than crash.
    }
  }

  Future<void> _persistHistory(List<HistoryEntry> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kHistoryKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _appendToHistory(HistoryEntry entry) async {
    final updated = [entry, ..._history];
    if (updated.length > _kMaxHistory) {
      updated.removeRange(_kMaxHistory, updated.length);
    }
    setState(() => _history = updated);
    await _persistHistory(updated);
  }

  Future<void> _deleteHistoryEntry(int index) async {
    if (index < 0 || index >= _history.length) return;
    final updated = List<HistoryEntry>.from(_history)..removeAt(index);
    setState(() => _history = updated);
    await _persistHistory(updated);
  }

  Future<void> _clearAllHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kHistoryKey);
    setState(() => _history = []);
  }

  Future<void> _openHistory() async {
    final selected = await Navigator.push<HistoryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => HistoryPage(
          history: _history,
          t: _t,
          onDelete: _deleteHistoryEntry,
          onClearAll: _clearAllHistory,
        ),
      ),
    );
    if (selected == null) return;
    final file = File(selected.imagePath);
    final fileExists = file.existsSync();
    setState(() {
      _result = selected.result;
      _imageFile = fileExists ? file : null;
      _translatedCondition = null;
      _translatedTreatment = null;
    });
    await _saveResult(selected.result);
    if (fileExists) await _saveImagePath(file.path);
    await _translateCurrentResult();
  }

  // -----------------------------------------------------------------
  // LANGUAGE SELECTION
  // -----------------------------------------------------------------
  Future<void> _onLanguageChanged(String? code) async {
    if (code == null || code == _langCode) return;
    if (_isSpeaking) await _tts.stop();
    setState(() {
      _langCode = code;
      _isSpeaking = false;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLangKey, code);
    await _translateCurrentResult();
  }

  // Re-translates whatever diagnosis is currently on screen into the
  // currently selected language. Falls back silently to the original
  // English text if the translation call fails (e.g. no internet, or
  // the free translation quota was hit) so the farmer always sees
  // *something* rather than an error.
  Future<void> _translateCurrentResult() async {
    if (_result == null) return;
    final source = _result!.lang;
    // Already written in the selected language (backend did the translation).
    if (source == _langCode) {
      setState(() {
        _translatedCondition = null;
        _translatedTreatment = null;
      });
      return;
    }
    setState(() => _isTranslating = true);
    final condition =
        await _translateLong(_result!.condition, source, _langCode);
    final treatment =
        await _translateLong(_result!.treatment, source, _langCode);
    if (!mounted) return;
    setState(() {
      _translatedCondition = condition;
      _translatedTreatment = treatment;
      _isTranslating = false;
    });
  }

  // Splits long text into sentences before calling the translation API,
  // since the free MyMemory endpoint used below caps request length.
  Future<String> _translateLong(
      String text, String sourceLang, String targetLang) async {
    if (text.trim().isEmpty) return text;
    final sentences = text.split(RegExp(r'(?<=[.!?])\s+'));
    final buffer = StringBuffer();
    for (final s in sentences) {
      if (s.trim().isEmpty) continue;
      buffer.write(await _translateChunk(s.trim(), sourceLang, targetLang));
      buffer.write(' ');
    }
    final joined = buffer.toString().trim();
    return joined.isEmpty ? text : joined;
  }

  // NOTE: this uses MyMemory's free, keyless translation endpoint, which
  // is fine for a prototype but rate-limited (~5000 words/day/IP) and not
  // agriculture-specific. For production, swap this for the Google
  // Cloud Translation API, or better yet, have your own backend return
  // pre-written, agronomist-reviewed treatment text per language so
  // farmers get accurate advice rather than a raw machine translation.
  Future<String> _translateChunk(
      String text, String sourceLang, String targetLang) async {
    final cacheKey = '$sourceLang>$targetLang::$text';
    final cached = _translationCache[cacheKey];
    if (cached != null) return cached;
    try {
      final uri = Uri.https('api.mymemory.translated.net', '/get', {
        'q': text,
        'langpair': '$sourceLang|$targetLang',
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final translated =
            data['responseData']?['translatedText']?.toString();
        if (translated != null &&
            translated.isNotEmpty &&
            !translated.contains('MYMEMORY WARNING')) {
          _translationCache[cacheKey] = translated;
          return translated;
        }
      }
    } catch (_) {
      // Fall through to returning the original text below.
    }
    return text;
  }

  // -----------------------------------------------------------------
  // TEXT-TO-SPEECH ("Listen" button, for farmers who can't read)
  // -----------------------------------------------------------------
  Future<void> _speakResult() async {
    if (_result == null) return;
    if (_isSpeaking) {
      await _tts.stop();
      setState(() => _isSpeaking = false);
      return;
    }
    final locale = kTtsLocale[_langCode] ?? 'en-US';
    try {
      final available = await _tts.isLanguageAvailable(locale);
      if (!(available == true || available == 1) && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          duration: Duration(seconds: 6),
          content: Text(
              'Voice for this language is not installed. Phone Settings > Text-to-speech > install voice data for this language.'),
        ));
      }
      await _tts.setLanguage(locale);
    } catch (_) {
      // Device may not have this language's voice installed; flutter_tts
      // will fall back to its default voice and still speak something.
    }
    await _tts.setSpeechRate(0.42); // slower, easier to follow
    await _tts.setPitch(1.0);
    final textToSpeak =
        '${_t['diagnosis']}: $_displayCondition. ${_t['treatment']}: $_displayTreatment';
    await _tts.speak(textToSpeak);
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null) return;

      setState(() {
        _imageFile = File(picked.path);
        _result = null;
        _translatedCondition = null;
        _translatedTreatment = null;
      });
      await _saveImagePath(picked.path);
    } catch (e) {
      if (source == ImageSource.camera && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Camera access denied.')),
        );
      }
    }
  }

  Future<void> _analyze() async {
    if (_imageFile == null) return;

    setState(() {
      _isAnalyzing = true;
      _result = null;
      _translatedCondition = null;
      _translatedTreatment = null;
    });

    try {
      final uri = Uri.parse('$kApiBaseUrl/detect');
      final request = http.MultipartRequest('POST', uri);
      request.files.add(
        await http.MultipartFile.fromPath('file', _imageFile!.path),
      );
      // Sent in case your backend wants to do its own (better, curated)
      // translation server-side. Safe to ignore on the backend if unused.
      request.fields['lang'] = _langCode;

      final streamedResponse =
          await request.send().timeout(const Duration(seconds: 150));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final result = DiagnosisResult.fromJson(decoded);
        setState(() => _result = result);
        await _saveResult(result);
        await _appendToHistory(HistoryEntry(
          timestamp: DateTime.now().millisecondsSinceEpoch,
          imagePath: _imageFile!.path,
          result: result,
        ));
        await _translateCurrentResult();
        if (_autoSpeak && mounted) await _speakResult();
      } else {
        // Show the real reason from the server (e.g. quota / bad key).
        String detail = '';
        try {
          detail = (jsonDecode(response.body)['detail'] ?? '').toString();
        } catch (_) {
          detail = response.body.length > 200
              ? response.body.substring(0, 200)
              : response.body;
        }
        setState(() {
          _result = DiagnosisResult(
            name: 'Error',
            condition: 'Analysis failed (${response.statusCode}). $detail',
            confidence: '0%',
            treatment: 'Try again.',
          );
        });
      }
    } catch (e) {
      setState(() {
        _result = DiagnosisResult(
          name: 'Error',
          condition: 'Analysis failed. Check backend. ($e)',
          confidence: '0%',
          treatment: 'Try again.',
        );
      });
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kResultKey);
    await prefs.remove(_kImagePathKey);
    if (_isSpeaking) await _tts.stop();
    setState(() {
      _imageFile = null;
      _result = null;
      _translatedCondition = null;
      _translatedTreatment = null;
      _isSpeaking = false;
    });
  }

  // -----------------------------------------------------------------
  // UI
  // -----------------------------------------------------------------
  Widget _buildLanguagePicker() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade800, width: 1),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _langCode,
          icon: const Icon(Icons.translate, color: Colors.grey, size: 18),
          dropdownColor: const Color(0xFF1C1C1F),
          style: const TextStyle(color: Colors.white, fontSize: 14),
          onChanged: _onLanguageChanged,
          items: kLanguages
              .map((lang) => DropdownMenuItem<String>(
                    value: lang['code'],
                    child: Text(lang['label']!),
                  ))
              .toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canAnalyze = _imageFile != null && !_isAnalyzing;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            children: [
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  children: [
                    TextSpan(text: 'Plant Detect '),
                    TextSpan(
                      text: 'Pro',
                      style: TextStyle(color: Color(0xFF22C55E)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: Icon(
                      _autoSpeak
                          ? Icons.record_voice_over
                          : Icons.voice_over_off,
                      color: _autoSpeak
                          ? const Color(0xFF4ADE80)
                          : Colors.grey,
                    ),
                    tooltip: 'Auto voice',
                    onPressed: _toggleAutoSpeak,
                    padding: const EdgeInsets.all(6),
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.history, color: Colors.grey),
                    tooltip: _t['history'],
                    onPressed: _openHistory,
                    padding: const EdgeInsets.all(6),
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 10),
                  _buildLanguagePicker(),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _t['subtitle']!,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ),
              const SizedBox(height: 32),

              // Image / picker area
              Container(
                width: double.infinity,
                height: 340,
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C1F),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.grey.shade800,
                    width: 1.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _imageFile != null
                    ? Image.file(_imageFile!, fit: BoxFit.contain)
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: () =>
                                      _pickImage(ImageSource.camera),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF16A34A),
                                    foregroundColor: Colors.white,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: Text(
                                    _t['openCamera']!,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextButton(
                                onPressed: () =>
                                    _pickImage(ImageSource.gallery),
                                child: Text(
                                  _t['uploadGallery']!,
                                  style: const TextStyle(
                                      color: Colors.grey, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),

              const SizedBox(height: 24),

              // Analyze button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: canAnalyze ? _analyze : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        canAnalyze ? const Color(0xFF16A34A) : const Color(0xFF1F2937),
                    foregroundColor:
                        canAnalyze ? Colors.white : Colors.grey,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    _isAnalyzing ? _t['analyzing']! : _t['runDiagnosis']!,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ),

              // Result card
              if (_result != null) ...[
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A).withOpacity(0.06),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFF16A34A).withOpacity(0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              _result!.name,
                              style: const TextStyle(
                                color: Color(0xFF4ADE80),
                                fontWeight: FontWeight.bold,
                                fontSize: 22,
                              ),
                            ),
                          ),
                          // Big, icon-first "Listen" button so a farmer who
                          // can't read the script can still act on the
                          // result just by tapping the speaker.
                          Material(
                            color: _isSpeaking
                                ? const Color(0xFF16A34A)
                                : const Color(0xFF16A34A).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(50),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(50),
                              onTap: _isTranslating ? null : _speakResult,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Icon(
                                  _isSpeaking
                                      ? Icons.volume_up
                                      : Icons.volume_up_outlined,
                                  color: _isSpeaking
                                      ? Colors.white
                                      : const Color(0xFF4ADE80),
                                  size: 26,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_result!.confidence} ${_t['confidence']}',
                        style: const TextStyle(
                            color: Colors.grey, fontSize: 11),
                      ),
                      const SizedBox(height: 16),
                      Text(_t['diagnosis']!,
                          style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                              letterSpacing: 1)),
                      const SizedBox(height: 4),
                      Text(_displayCondition,
                          style: const TextStyle(color: Color(0xFFE3E3E3))),
                      const SizedBox(height: 12),
                      Text(_t['treatment']!,
                          style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                              letterSpacing: 1)),
                      const SizedBox(height: 4),
                      Text(_displayTreatment,
                          style: const TextStyle(color: Color(0xFFE3E3E3))),
                      if (_isTranslating) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _t['translating']!,
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isTranslating ? null : _speakResult,
                          icon: Icon(
                              _isSpeaking ? Icons.stop : Icons.volume_up,
                              size: 18),
                          label: Text(_isSpeaking ? _t['stop']! : _t['listen']!),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF4ADE80),
                            side: const BorderSide(color: Color(0xFF16A34A)),
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_imageFile != null && !_isAnalyzing) ...[
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _clearHistory,
                  child: Text(
                    _t['clearCurrent']!,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// A scrollable list of past scans. Tapping an entry loads it back onto the
// home screen (photo + diagnosis + treatment); swiping it away or using the
// app bar action deletes it.
class HistoryPage extends StatefulWidget {
  final List<HistoryEntry> history;
  final Map<String, String> t;
  final void Function(int index) onDelete;
  final VoidCallback onClearAll;

  const HistoryPage({
    super.key,
    required this.history,
    required this.t,
    required this.onDelete,
    required this.onClearAll,
  });

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late List<HistoryEntry> _items;

  @override
  void initState() {
    super.initState();
    _items = List<HistoryEntry>.from(widget.history);
  }

  String _formatDate(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}  ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1F),
        title: Text(widget.t['clearHistory']!,
            style: const TextStyle(color: Colors.white)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      widget.onClearAll();
      setState(() => _items = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131314),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131314),
        title: Text(widget.t['history']!),
        actions: [
          if (_items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: widget.t['clearHistory'],
              onPressed: _confirmClearAll,
            ),
        ],
      ),
      body: _items.isEmpty
          ? Center(
              child: Text(
                widget.t['noHistory']!,
                style: const TextStyle(color: Colors.grey),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final entry = _items[index];
                final file = File(entry.imagePath);
                final fileExists = file.existsSync();
                return Dismissible(
                  key: ValueKey(entry.timestamp),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: Colors.red.shade900,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    margin: const EdgeInsets.only(bottom: 12),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    widget.onDelete(index);
                    setState(() => _items.removeAt(index));
                  },
                  child: Card(
                    color: const Color(0xFF1C1C1F),
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(10),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: fileExists
                            ? Image.file(file,
                                width: 56, height: 56, fit: BoxFit.cover)
                            : Container(
                                width: 56,
                                height: 56,
                                color: Colors.grey.shade800,
                                child: const Icon(Icons.eco,
                                    color: Colors.grey),
                              ),
                      ),
                      title: Text(
                        entry.result.name,
                        style: const TextStyle(
                          color: Color(0xFF4ADE80),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        '${entry.result.condition}\n${_formatDate(entry.timestamp)}',
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                      onTap: () => Navigator.pop(context, entry),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
