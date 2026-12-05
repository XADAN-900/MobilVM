// Telefonun dili uygulamanın hazır ~100 dilinden biri değilse, arayüz metinleri ilk açılışta
// Google Çeviri'nin anahtarsız uç noktasından (translate.googleapis.com/translate_a/single, client=gtx)
// o dile çevrilir ve telefona kaydedilir. Sonraki açılışlarda internet gerekmez; uygulama
// güncellenip yeni metin eklendiğinde yalnızca yeni metinler istenir.
import 'dart:convert';
import 'dart:io';

import 'l10n.dart';

const _endpoint = 'https://translate.googleapis.com/translate_a/single';
final _placeholder = RegExp(r'\{\d+\}');

/// Şu an yüklü canlı çeviri: dil kodu ve tablosu (İngilizce metin -> çeviri).
String? liveLanguage;
final Map<String, String> liveTable = {};

/// Çevrilecek tüm İngilizce metinler (elle çevrilmiş tablo eksiksizdir, anahtarları tam liste).
Iterable<String> get allKeys => translations['de']!.keys;

/// Uç noktanın JSON yanıtından düz metni çıkarır: [[["çeviri","kaynak",...], ...], ...]
String parseGtx(String body) {
  final data = jsonDecode(body) as List;
  final segs = data.isEmpty ? const [] : (data[0] as List? ?? const []);
  return segs.map((s) => (s is List && s.isNotEmpty && s[0] is String) ? s[0] as String : '').join();
}

/// Metinleri ~1800 karakterlik satır gruplarına böler (tek istekte çok satır).
List<List<String>> batches(List<String> items, {int limit = 1800}) {
  final out = <List<String>>[];
  var cur = <String>[];
  var size = 0;
  for (final s in items) {
    if (cur.isNotEmpty && size + s.length > limit) {
      out.add(cur);
      cur = [];
      size = 0;
    }
    cur.add(s);
    size += s.length + 1;
  }
  if (cur.isNotEmpty) out.add(cur);
  return out;
}

/// Çeviri yer tutucuları korudu mu?
bool samePlaceholders(String a, String b) {
  List<String> ph(String s) => _placeholder.allMatches(s).map((m) => m[0]!).toList()..sort();
  return ph(a).join() == ph(b).join();
}

Future<String> _request(HttpClient http, String text, String tl) async {
  final uri = Uri.parse('$_endpoint?client=gtx&sl=en&tl=${Uri.encodeQueryComponent(tl)}&dt=t');
  for (var attempt = 0;; attempt++) {
    try {
      final req = await http.postUrl(uri);
      req.headers.contentType = ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
      req.write('q=${Uri.encodeQueryComponent(text)}');
      final res = await req.close().timeout(const Duration(seconds: 20));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      return parseGtx(body);
    } catch (_) {
      if (attempt >= 2) rethrow;
      await Future<void>.delayed(Duration(seconds: 2 + attempt * 3));
    }
  }
}

/// Google'ın kod farkları: İbranice iw, Filipince tl, Norveççe no, Çince zh-CN / zh-TW.
String googleCode(String languageCode, {String? scriptCode, String? countryCode}) {
  final l = languageCode.toLowerCase();
  if (l == 'zh') {
    final hant = scriptCode == 'Hant' || const {'TW', 'HK', 'MO'}.contains(countryCode);
    return hant ? 'zh-TW' : 'zh-CN';
  }
  return const {'he': 'iw', 'fil': 'tl', 'nb': 'no', 'nn': 'no', 'jv': 'jw'}[l] ?? l;
}

File _cacheFile(String code) => File('${Directory.systemTemp.parent.path}/files/strata_i18n_$code.json');

/// Önce telefondaki kayıttan yükler; eksik metin varsa uç noktadan çevirir. Değişiklik olduysa true.
Future<bool> loadLiveTranslation(String code, String googleLang) async {
  var changed = false;
  if (liveLanguage != code) {
    liveTable.clear();
    liveLanguage = null;
    try {
      final f = _cacheFile(code);
      if (await f.exists()) {
        liveTable.addAll((jsonDecode(await f.readAsString()) as Map).cast<String, String>());
        liveLanguage = code;
        changed = true;
      }
    } catch (_) {}
  }
  final todo = allKeys.where((k) => !liveTable.containsKey(k)).toList();
  if (todo.isEmpty) return changed;

  final http = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  final got = <String, String>{};
  try {
    final multi = todo.where((s) => s.contains('\n')).toList();
    for (final group in batches(todo.where((s) => !s.contains('\n')).toList())) {
      List<String> lines;
      try {
        lines = (await _request(http, group.join('\n'), googleLang)).split('\n');
      } catch (_) {
        lines = const [];
      }
      if (lines.length == group.length) {
        for (var i = 0; i < group.length; i++) {
          final d = lines[i].trim();
          if (d.isNotEmpty && samePlaceholders(group[i], d)) {
            got[group[i]] = d;
          } else {
            multi.add(group[i]);
          }
        }
      } else {
        multi.addAll(group);
      }
    }
    for (final s in multi) {
      try {
        final d = (await _request(http, s, googleLang)).trim();
        if (d.isNotEmpty && samePlaceholders(s, d) && '\n'.allMatches(d).length == '\n'.allMatches(s).length) {
          got[s] = d;
        }
      } catch (_) {}
    }
  } finally {
    http.close(force: true);
  }
  if (got.isEmpty) return changed;
  liveTable.addAll(got);
  liveLanguage = code;
  try {
    final f = _cacheFile(code);
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode(liveTable));
  } catch (_) {}
  return true;
}
