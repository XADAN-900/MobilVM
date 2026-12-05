import 'l10n.dart';
import 'live_translate.dart';
import 'state.dart';

/// Uygulamanın dilleri: hepsi https://translate.googleapis.com/translate_a/single ile çevrildi
/// (scripts/i18n_build.py derlemede ~100 dil üretir; listede olmayan dil telefonda canlı çevrilir).
const languages = languageNames;

/// Sağdan sola yazılan diller.
const rtlLanguages = rtlLanguageCodes;

/// Telefonun dil ayarını (ör. zh-Hant-TW, iw, in, nb-NO) uygulamanın dil koduna çevirir; yoksa null.
String? languageFor(String languageCode, {String? scriptCode, String? countryCode}) {
  var l = languageCode.toLowerCase();
  l = const {'iw': 'he', 'in': 'id', 'ji': 'yi', 'tl': 'fil', 'no': 'nb', 'nn': 'nb', 'jw': 'jv'}[l] ?? l;
  if (l == 'zh') {
    final hant = scriptCode == 'Hant' || const {'TW', 'HK', 'MO'}.contains(countryCode);
    l = hant ? 'zh_Hant' : 'zh';
  }
  return languages.containsKey(l) ? l : null;
}

String _fill(String s, List<Object?> args) {
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  return s;
}

/// Çok dilli metin: t('Türkçe', 'English', [argümanlar]).
/// İngilizce metin anahtardır; diğer diller l10n.dart'taki tablolardan gelir.
String t(String tr, String en, [List<Object?> args = const []]) {
  final lang = app.lang;
  final s = switch (lang) {
    'en' => en,
    // Türkçe de uç noktadan gelir; hiçbir tablo yoksa koddaki Türkçe yedek kullanılır
    'tr' => _lookup(lang, en, tr),
    _ => _lookup(lang, en),
  };
  return _fill(s, args);
}

/// Hazır tablo; yoksa telefonda canlı çevrilmiş tablo; o da yoksa İngilizce.
String _lookup(String lang, String en, [String? fallback]) =>
    translations[lang]?[en] ?? (lang == liveLanguage ? liveTable[en] : null) ?? fallback ?? en;

/// Yalnızca İngilizce anahtarı olan metinler (ör. "Other / Unknown (64-bit)").
String tx(String en, [List<Object?> args = const []]) => _fill(app.lang == 'en' ? en : _lookup(app.lang, en), args);

/// Sağdan sola yazılan bir dil mi (canlı çevrilen Yidiş, Divehi vb. dahil)?
bool isRtl(String lang) => rtlLanguages.contains(lang) || const {'yi', 'dv', 'syr', 'arc'}.contains(lang);

/// Dilin görünen adı.
String languageName(String lang) => languages[lang] ?? lang;
