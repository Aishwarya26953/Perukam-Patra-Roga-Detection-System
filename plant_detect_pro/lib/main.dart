import 'package:flutter_localizations/flutter_localizations.dart';
import 'localization.dart';
import 'result_translator.dart';
import 'dart:convert';
import 'offline.dart' as local;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'photos_native.dart' if (dart.library.html) 'photos_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
const bool _localLaptop = kIsWeb && bool.fromEnvironment('LOCAL_LAPTOP');
const String kApiBaseUrl = _localLaptop
    ? 'http://127.0.0.1:8000'
    : "https://plant-detect-pro-3.onrender.com";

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
    'subtitle': 'நிபுணர் ஏஐ கண்டறிதல் (தரவு சேமிக்கப்பட்டது)',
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
    'subtitle': 'నిపుణుల ఏఐ నిర్ధారణ (డేటా సేవ్ చేయబడింది)',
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
    'subtitle': 'નિષ્ણાત એઆઈ નિદાન (ડેટા સાચવ્યો)',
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
    'subtitle': 'ਮਾਹਰ ਏਆਈ ਨਿਦਾਨ (ਡਾਟਾ ਸੁਰੱਖਿਅਤ)',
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

final _appLocale = ValueNotifier(const Locale("en"));

void main() {
  runApp(const PlantDetectApp());
}

class PlantDetectApp extends StatelessWidget {
  const PlantDetectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
        valueListenable: _appLocale,
        builder: (_, locale, __) => MaterialApp(
              locale: locale,
              supportedLocales: codes.map((code) => Locale(code)),
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              title:
                  '${tr(locale.languageCode, 'Plant Disease')} ${tr(locale.languageCode, 'Detection')}',
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                  brightness: Brightness.dark,
                  fontFamilyFallback: const [
                    'NotoSansKannada',
                    'NotoSansTelugu',
                    'NotoSansDevanagari',
                    'NotoSansTamil',
                    'NotoSansBengali',
                    'NotoSansGujarati',
                    'NotoSansGurmukhi',
                  ]).copyWith(
                scaffoldBackgroundColor: const Color(0xFF131314),
                colorScheme: const ColorScheme.dark(
                  primary: Color(0xFF16A34A), // green-600
                ),
              ),
              builder: (context, child) => ColoredBox(
                color: const Color(0xFF131314),
                child: Center(
                    child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: child,
                )),
              ),
              home: const HomePage(),
            ));
  }
}

class DiagnosisResult {
  final String name;
  final String condition;
  final String confidence;
  final String treatment;
  // Language the backend wrote the text in ('en' if backend didn't say).
  final String lang;
  final bool offline;

  DiagnosisResult({
    required this.name,
    required this.condition,
    required this.confidence,
    required this.treatment,
    this.lang = 'en',
    this.offline = false,
  });

  factory DiagnosisResult.fromJson(Map<String, dynamic> json) {
    return DiagnosisResult(
      name: json['name']?.toString() ?? 'Unknown',
      condition: json['condition']?.toString() ?? 'Unknown',
      confidence: json['confidence']?.toString() ?? '0%',
      treatment: json['treatment']?.toString() ?? '',
      offline: json['offline'] == true,
      lang: json['lang']?.toString() ?? 'en',
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'condition': condition,
        'confidence': confidence,
        'treatment': treatment,
        'lang': lang,
        'offline': offline,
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
  XFile? _imageFile;
  String _photoKey = '';

  Future<void> _prunePhotos() =>
      prunePhotos({_photoKey, ..._history.map((entry) => entry.imagePath)});
  DiagnosisResult? _result;
  bool _isAnalyzing = false;
  bool _offline = false;
  String _crop = local.general;

  Future<void> _changeMode(bool value) async {
    setState(() {
      _offline = value;
      _translatedName = null;
      _translationFailed = false;
      _translatedCondition = null;
      _translatedTreatment = null;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('offline_mode', value);
    if (mounted) await _translateCurrentResult();
  }

  Future<void> _showResult(DiagnosisResult result) async {
    if (!mounted) return;
    setState(() => _result = result);
    await _saveResult(result);
    await _appendToHistory(HistoryEntry(
      timestamp: DateTime.now().millisecondsSinceEpoch,
      imagePath: _photoKey,
      result: result,
    ));
    await _translateCurrentResult();
    if (_autoSpeak &&
        mounted &&
        !_translationFailed &&
        identical(_result, result)) await _speakResult();
  }

  final ImagePicker _picker = ImagePicker();

  // --- Language + translation state -----------------------------------
  String _langCode = 'en';
  String? _translatedCondition;
  String? _translatedTreatment;
  bool _isTranslating = false;
  final _translator = ResultTranslator();
  int _translationVersion = 0;
  bool _translationFailed = false;
  String? _translatedName;
  String _l(String text) => tr(_langCode, text);
  String get _displayName => _translatedName ?? _l(_result?.name ?? '');
  String get _displayConfidence {
    final r = _result!;
    if (r.offline) return '${_l("Offline")} | ${_l(r.confidence)}';
    final score = RegExp(r'[0-9]+(?:[.,][0-9]+)?').firstMatch(r.confidence)?[0];
    return "${score == null ? _l('Unknown') : '$score%'} ${_t['confidence']}";
  }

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
      _translatedCondition ?? _l(_result?.condition ?? '');
  String get _displayTreatment =>
      _translatedTreatment ?? _l(_result?.treatment ?? '');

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
    if (!mounted) return;
    setState(() => _offline = prefs.getBool('offline_mode') ?? false);
    final savedResult = prefs.getString(_kResultKey);
    final savedImagePath = prefs.getString(_kImagePathKey);
    final savedLang = prefs.getString(_kLangKey);
    final savedAuto = prefs.getBool(_kAutoSpeakKey);
    if (savedAuto != null) setState(() => _autoSpeak = savedAuto);

    if (savedLang != null && kStrings.containsKey(savedLang)) {
      _appLocale.value = Locale(savedLang);
      setState(() => _langCode = savedLang);
    }
    if (savedResult != null) {
      setState(() {
        _result = DiagnosisResult.fromJson(jsonDecode(savedResult));
      });
    }
    if (savedImagePath != null) {
      final photo = await loadPhoto(savedImagePath);
      if (!mounted || _imageFile != null) return;
      setState(() {
        _imageFile = photo;
        _photoKey = savedImagePath;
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
    await _prunePhotos();
  }

  Future<void> _deleteHistoryEntry(int index) async {
    if (index < 0 || index >= _history.length) return;
    final updated = List<HistoryEntry>.from(_history)..removeAt(index);
    setState(() => _history = updated);
    await _persistHistory(updated);
    await _prunePhotos();
  }

  Future<void> _clearAllHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kHistoryKey);
    setState(() => _history = []);
    await _prunePhotos();
  }

  Future<void> _openHistory() async {
    final selected = await Navigator.push<HistoryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => HistoryPage(
          history: _history,
          t: _t,
          translate: (r, text) => _field(r, text, _langCode),
          onDelete: _deleteHistoryEntry,
          onClearAll: _clearAllHistory,
        ),
      ),
    );
    if (selected == null) return;
    final file = await loadPhoto(selected.imagePath);
    if (!mounted) return;
    setState(() {
      _result = selected.result;
      _imageFile = file;
      _photoKey = selected.imagePath;
      _translatedName = null;
      _translationFailed = false;
      _translatedCondition = null;
      _translatedTreatment = null;
    });
    await _saveResult(selected.result);
    await _saveImagePath(_photoKey);
    await _prunePhotos();
    await _translateCurrentResult();
  }

  // -----------------------------------------------------------------
  // LANGUAGE SELECTION
  // -----------------------------------------------------------------
  Future<void> _onLanguageChanged(String? code) async {
    if (code == null || code == _langCode) return;
    if (_isSpeaking) await _tts.stop();
    if (!mounted) return;
    _appLocale.value = Locale(code);
    setState(() {
      _langCode = code;
      _isSpeaking = false;
    });
    final pending = _translateCurrentResult();
    final prefs = await SharedPreferences.getInstance();
    if (code == _langCode) await prefs.setString(_kLangKey, code);
    await pending;
  }

  Future<String> _field(DiagnosisResult r, String text, String target) async {
    if (r.offline || r.name == 'Error') return tr(target, text);
    return _translator.translate(text, r.lang, target, allowNetwork: !_offline);
  }

  Future<void> _translateCurrentResult() async {
    final r = _result;
    final version = ++_translationVersion;
    if (!mounted || r == null) return;
    final target = _langCode;
    setState(() {
      _translatedName = null;
      _translatedCondition = null;
      _translatedTreatment = null;
      _translationFailed = false;
      _isTranslating = !r.offline;
    });
    var failed = false;
    final fields =
        await Future.wait([r.name, r.condition, r.treatment].map((text) async {
      try {
        return await _field(r, text, target);
      } catch (_) {
        failed = true;
        return text;
      }
    }));
    if (!mounted || version != _translationVersion || !identical(_result, r))
      return;
    setState(() {
      _translatedName = fields[0];
      _translatedCondition = fields[1];
      _translatedTreatment = fields[2];
      _translationFailed = failed;
      _isTranslating = false;
    });
  }

  Future<void> _speakResult() async {
    final result = _result;
    if (result == null || _isTranslating || _translationFailed) return;
    if (_isSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _isSpeaking = false);
      return;
    }
    final code = _langCode;
    final locale = kTtsLocale[code]!;
    try {
      final available = await _tts.isLanguageAvailable(locale);
      if (available == false || available == 0)
        throw StateError('Missing voice');
      final status = await _tts.setLanguage(locale);
      if (status == 0) throw StateError('Missing voice');
      await _tts.setSpeechRate(0.42);
      await _tts.setPitch(1.0);
      if (!mounted || code != _langCode || !identical(result, _result)) return;
      await _tts.speak(
          '$_displayName. ${_t['diagnosis']}: $_displayCondition. ${_t['treatment']}: $_displayTreatment');
    } catch (_) {
      if (mounted && code == _langCode) {
        setState(() => _isSpeaking = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                _l('Install a voice for this language in device settings.'))));
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = source == ImageSource.camera
          ? await takePhoto(context, _picker, liveCrop: _offline ? _crop : null)
          : await _picker.pickImage(
              source: source, imageQuality: 85, maxWidth: 1600);
      if (picked == null) return;
      final key = await savePhoto(picked);
      if (!mounted) return;

      setState(() {
        _imageFile = picked;
        _photoKey = key;
        _result = null;
        _isTranslating = false;
        _translatedName = null;
        _translationFailed = false;
        _translatedCondition = null;
        _translatedTreatment = null;
      });
      await _saveImagePath(key);
      await (await SharedPreferences.getInstance()).remove(_kResultKey);
      await _prunePhotos();
      if (mounted && _offline) await _analyze();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(source == ImageSource.camera
                  ? _l('Check camera access and try again.')
                  : _l('Choose a clear photo of a leaf.'))),
        );
      }
    }
  }

  Future<bool> _confirmCapsicum() async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(_l(local.confirmPepper)),
            content: Text(_l(local.pepperLimit)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(_l('No / unsure'))),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(_l('Yes, capsicum'))),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _analyze() async {
    if (_imageFile == null) return;

    setState(() {
      _isAnalyzing = true;
      _result = null;
      _isTranslating = false;
      _translatedName = null;
      _translationFailed = false;
      _translatedCondition = null;
      _translatedTreatment = null;
    });

    try {
      if (_offline) {
        final scan = await local.scan(await _imageFile!.readAsBytes(), _crop);
        if (!mounted) return;
        if (local.needsPepperCheck(_crop, scan) && !await _confirmCapsicum()) {
          if (!mounted) return;
          setState(() => _result = DiagnosisResult(
              name: 'Leaf not identified',
              condition: 'Uncertain match',
              confidence: 'Low',
              treatment: local.pepperLimit,
              offline: true));
          return;
        }
        await _showResult(DiagnosisResult(
          name: scan.name,
          condition: scan.condition,
          confidence: scan.confidence,
          treatment: scan.treatment,
          offline: true,
        ));
        return;
      }
      final uri = Uri.parse('$kApiBaseUrl/detect');
      final request = http.MultipartRequest('POST', uri);
      request.files.add(
        http.MultipartFile.fromBytes('file', await _imageFile!.readAsBytes(),
            filename: _imageFile!.name),
      );
      // Sent in case your backend wants to do its own (better, curated)
      // translation server-side. Safe to ignore on the backend if unused.
      request.fields['lang'] = _langCode;

      final streamedResponse =
          await request.send().timeout(const Duration(seconds: 150));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final decoded =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        final result = DiagnosisResult.fromJson(decoded);
        await _showResult(result);
      } else {
        // Show the real reason from the server (e.g. quota / bad key).
        String detail = '';
        try {
          detail = (jsonDecode(utf8.decode(response.bodyBytes))['detail'] ?? '')
              .toString();
        } catch (_) {
          detail = response.body.length > 200
              ? response.body.substring(0, 200)
              : response.body;
        }
        setState(() {
          _result = DiagnosisResult(
            name: 'Error',
            condition: _langCode == 'en'
                ? 'Analysis failed (${response.statusCode}). $detail'
                : 'Analysis failed',
            confidence: '0%',
            treatment: 'Check your connection and try again later.',
          );
        });
      }
    } catch (e) {
      setState(() {
        _result = DiagnosisResult(
          name: 'Error',
          condition: 'Analysis failed',
          confidence: '0%',
          treatment: _offline
              ? 'Choose a clear photo of a leaf.'
              : 'Check your connection and try again later.',
        );
      });
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kResultKey);
    await prefs.remove(_kImagePathKey);
    if (_isSpeaking) await _tts.stop();
    setState(() {
      _imageFile = null;
      _photoKey = '';
      _result = null;
      _isTranslating = false;
      _translatedName = null;
      _translationFailed = false;
      _translatedCondition = null;
      _translatedTreatment = null;
      _isSpeaking = false;
    });
    await _prunePhotos();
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
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      children: [
                        TextSpan(text: '${_l("Plant Disease")} '),
                        TextSpan(
                          text: _l('Detection'),
                          style: TextStyle(color: Color(0xFF22C55E)),
                        ),
                      ],
                    ),
                  )),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: Icon(
                      _autoSpeak
                          ? Icons.record_voice_over
                          : Icons.voice_over_off,
                      color: _autoSpeak ? const Color(0xFF4ADE80) : Colors.grey,
                    ),
                    tooltip: _l('Auto voice'),
                    onPressed: _toggleAutoSpeak,
                    padding: const EdgeInsets.all(6),
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.history, color: Colors.grey),
                    tooltip: _t['history'],
                    onPressed: _isAnalyzing ? null : _openHistory,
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
              if (kIsWeb ||
                  defaultTargetPlatform == TargetPlatform.android) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_l('Offline mode')),
                  subtitle:
                      Text(_l(_offline ? 'On device' : 'Online \u00b7 Gemini')),
                  value: _offline,
                  onChanged:
                      _isAnalyzing || _isTranslating ? null : _changeMode,
                ),
                if (_offline) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _crop,
                    isExpanded: true,
                    decoration:
                        InputDecoration(labelText: _l('Crop (optional)')),
                    items: [local.general, ...local.crops]
                        .map((name) => DropdownMenuItem(
                            value: name, child: Text(_l(name))))
                        .toList(),
                    onChanged: _isAnalyzing
                        ? null
                        : (name) {
                            setState(() => _crop = name!);
                            if (_imageFile != null) _analyze();
                          },
                  ),
                  const SizedBox(height: 8),
                  Text(
                      _l(_crop == local.capsicum
                          ? local.pepperLimit
                          : 'Only 14 crops are supported. Other leaves may be misidentified.'),
                      style: const TextStyle(color: Colors.grey, fontSize: 13)),
                ],
              ],
              const SizedBox(height: 16),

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
                    ? preview(_imageFile!)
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
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 16),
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

              if (_offline && _imageFile != null && !_isAnalyzing)
                Wrap(alignment: WrapAlignment.center, children: [
                  TextButton.icon(
                      icon: const Icon(Icons.camera_alt),
                      label: Text(_l('Live camera')),
                      onPressed: () => _pickImage(ImageSource.camera)),
                  TextButton.icon(
                      icon: const Icon(Icons.photo_library),
                      label: Text(_l('Gallery')),
                      onPressed: () => _pickImage(ImageSource.gallery)),
                ]),
              // Analyze button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: canAnalyze ? _analyze : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canAnalyze
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF1F2937),
                    foregroundColor: canAnalyze ? Colors.white : Colors.grey,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    _isAnalyzing
                        ? _t['analyzing']!
                        : _offline
                            ? _l('Analyze offline')
                            : _t['runDiagnosis']!,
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
                              _displayName,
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
                              onTap: _isTranslating || _translationFailed
                                  ? null
                                  : _speakResult,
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
                        _displayConfidence,
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 11),
                      ),
                      const SizedBox(height: 16),
                      if (_translationFailed)
                        Text(
                            _l('Translation unavailable. Original text shown.'),
                            style: const TextStyle(color: Colors.amber)),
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
                          onPressed: _isTranslating || _translationFailed
                              ? null
                              : _speakResult,
                          icon: Icon(_isSpeaking ? Icons.stop : Icons.volume_up,
                              size: 18),
                          label:
                              Text(_isSpeaking ? _t['stop']! : _t['listen']!),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF4ADE80),
                            side: const BorderSide(color: Color(0xFF16A34A)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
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
  final Future<String> Function(DiagnosisResult, String) translate;
  final void Function(int index) onDelete;
  final VoidCallback onClearAll;

  const HistoryPage({
    super.key,
    required this.history,
    required this.t,
    required this.translate,
    required this.onDelete,
    required this.onClearAll,
  });

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late List<HistoryEntry> _items;
  final _fields = <String, Future<String>>{};
  Widget _historyText(HistoryEntry entry, String text, TextStyle style,
      {String suffix = ''}) {
    final key = '${entry.timestamp}:$text';
    return FutureBuilder<String>(
      future:
          _fields.putIfAbsent(key, () => widget.translate(entry.result, text)),
      builder: (context, snapshot) => Text(
          '${snapshot.hasError ? text : snapshot.data ?? widget.t["translating"]!}$suffix',
          style: style),
    );
  }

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
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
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
                        child: thumbnail(entry.imagePath),
                      ),
                      title: _historyText(
                        entry,
                        entry.result.name,
                        const TextStyle(
                          color: Color(0xFF4ADE80),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: _historyText(
                        entry,
                        entry.result.condition,
                        const TextStyle(color: Colors.grey, fontSize: 12),
                        suffix: '\n${_formatDate(entry.timestamp)}',
                      ),
                      isThreeLine: true,
                      trailing:
                          const Icon(Icons.chevron_right, color: Colors.grey),
                      onTap: () => Navigator.pop(context, entry),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
