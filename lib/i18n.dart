import 'l10n.dart';
export 'l10n.dart' show humanLanguages;
import 'state.dart';

/// Uygulamanın desteklediği diller: 8 elle çevrilmiş dil + makine çevirisiyle ~100 dil
/// (scripts/i18n_build.py üretir; telefonun dili hangisiyse o seçilir).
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
    'tr' => tr,
    'en' => en,
    _ => translations[lang]?[en] ?? en,
  };
  return _fill(s, args);
}

/// Yalnızca İngilizce anahtarı olan metinler (ör. "Other / Unknown (64-bit)").
String tx(String en, [List<Object?> args = const []]) =>
    _fill(app.lang == 'en' ? en : translations[app.lang]?[en] ?? en, args);
