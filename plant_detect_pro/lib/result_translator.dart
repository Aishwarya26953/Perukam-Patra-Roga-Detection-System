import 'dart:convert';
import 'package:http/http.dart' as http;
import 'localization.dart';

const _scripts = {
  'kn': [0xC80, 0xCFF],
  'te': [0xC00, 0xC7F],
  'hi': [0x900, 0x97F],
  'mr': [0x900, 0x97F],
  'ta': [0xB80, 0xBFF],
  'bn': [0x980, 0x9FF],
  'gu': [0xA80, 0xAFF],
  'pa': [0xA00, 0xA7F],
};

bool hasScript(String value, String code) {
  final range = _scripts[code];
  if (range == null) return RegExp('[A-Za-z]').hasMatch(value);
  return value.runes.any((n) => n >= range.first && n <= range.last);
}

String? localText(String text, String target) {
  final value = text.trim();
  final normalized = value.toLowerCase();
  for (final key in messages.keys) {
    if (key.toLowerCase() == normalized || messages[key]!.contains(value)) {
      return tr(target, key);
    }
  }
  if (normalized == 'healthy') return tr(target, 'Appears healthy');
  if (value.startsWith('Possible ') &&
      messages.containsKey(value.substring(9))) {
    return tr(target, value);
  }
  return null;
}

// MyMemory limits the UTF-8 byte length of each query, not the character count.
Iterable<String> translationParts(String text) sync* {
  var chunk = '';
  for (final word in text.trim().split(RegExp(r'\s+'))) {
    if (utf8.encode('$chunk $word').length > 480 && chunk.isNotEmpty) {
      yield chunk;
      chunk = '';
    }
    if (utf8.encode(word).length > 480) {
      for (final rune in word.runes) {
        final letter = String.fromCharCode(rune);
        if (utf8.encode(chunk + letter).length > 480) {
          yield chunk;
          chunk = '';
        }
        chunk += letter;
      }
    } else {
      chunk = chunk.isEmpty ? word : '$chunk $word';
    }
  }
  if (chunk.isNotEmpty) yield chunk;
}

class ResultTranslator {
  final _cache = <String, Future<String>>{};

  Future<String> translate(String text, String source, String target,
      {required bool allowNetwork}) async {
    if (text.trim().isEmpty) return text;
    final known = localText(text, target);
    if (known != null) return known;
    // Older Gemini responses included a duplicate name in English.
    final value = target != 'en' && hasScript(text, target)
        ? text.replaceAll(RegExp(r'\s*\([A-Za-z .-]+\)'), '').trim()
        : text;
    if (source == target && hasScript(value, target)) {
      if (target == 'en' || !RegExp(r'[A-Za-z]{2,}').hasMatch(value))
        return value;
      final mixed = StringBuffer();
      var pos = 0;
      for (final part
          in RegExp(r'[A-Za-z]+(?:[ -][A-Za-z]+)*').allMatches(value)) {
        mixed.write(value.substring(pos, part.start));
        mixed.write(await translate(part[0]!, 'en', target,
            allowNetwork: allowNetwork));
        pos = part.end;
      }
      return mixed.toString() + value.substring(pos);
    }
    if (!RegExp(r'[a-zA-Z\u0900-\u0d7f]').hasMatch(value)) return value;
    final from =
        hasScript(value, 'en') && !hasScript(value, source) ? 'en' : source;
    if (from == target && target == 'en' && hasScript(value, 'en'))
      return value;
    if (from == target) throw const FormatException('Unexpected script');
    final pieces = <String>[];
    for (final part in translationParts(value)) {
      final key = '$from>$target:$part';
      if (!allowNetwork && !_cache.containsKey(key)) {
        throw const FormatException('No offline translation');
      }
      try {
        final translated =
            await _cache.putIfAbsent(key, () => _request(part, from, target));
        pieces.add(translated);
      } catch (_) {
        _cache.remove(key);
        rethrow;
      }
    }
    return pieces.join(' ');
  }

  Future<String> _request(String part, String source, String target) async {
    final url = Uri.https('api.mymemory.translated.net', '/get',
        {'q': part, 'langpair': '$source|$target'});
    final res = await http.get(url).timeout(const Duration(seconds: 10));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    final out =
        data['responseData']?['translatedText']?.toString().trim() ?? '';
    if (res.statusCode != 200 ||
        data['responseStatus'].toString() != '200' ||
        out.isEmpty ||
        out.contains('MYMEMORY WARNING') ||
        !hasScript(out, target)) {
      throw const FormatException('Translation unavailable');
    }
    return out;
  }
}
