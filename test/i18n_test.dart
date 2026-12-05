import 'package:flutter_test/flutter_test.dart';
import 'package:strata_vm/live_translate.dart';
import 'package:strata_vm/models.dart';
import 'package:strata_vm/state.dart';

void main() {
  tearDown(() => app.languageOverride = null);

  test('ilk açılış İngilizce', () {
    expect(app.lang, 'en');
    expect(t('Ayarlar', 'Settings'), 'Settings');
  });

  test('8 dil çalışıyor', () {
    final expected = {
      'en': 'Settings',
      'de': 'Einstellungen',
      'fr': 'Paramètres',
      'es': 'Ajustes',
      'pt': 'Configurações',
      'ru': 'Настройки',
      'tr': 'Ayarlar',
      'ar': 'الإعدادات',
    };
    expect(languages.keys.toSet().containsAll(expected.keys), isTrue);
    expect(humanLanguages, expected.keys.toSet());
    for (final e in expected.entries) {
      app.languageOverride = e.key;
      expect(t('Ayarlar', 'Settings'), e.value, reason: e.key);
    }
  });

  test('yer tutucular ve OS adları', () {
    app.languageOverride = 'de';
    expect(t('"{0}" silinsin mi?', 'Delete "{0}"?', ['XP']), '„XP“ löschen?');
    expect(osById('custom').label, 'Andere / Unbekannt (64-Bit)');
    app.languageOverride = 'tr';
    expect(osById('linux64').label, 'Linux (64-bit, diğer)');
    app.languageOverride = 'ar';
    expect(rtlLanguages.contains(app.lang), isTrue);
  });

  test('telefon dili eşleme', () {
    expect(languageFor('tr'), 'tr');
    expect(languageFor('en', countryCode: 'GB'), 'en');
    expect(languageFor('xx'), isNull);
    // Makine çevirisi tabloları derlemede üretildiyse eski Android kodları da eşlenir
    if (languages.containsKey('he')) expect(languageFor('iw'), 'he');
    if (languages.containsKey('id')) expect(languageFor('in'), 'id');
    if (languages.containsKey('zh_Hant')) {
      expect(languageFor('zh', scriptCode: 'Hant'), 'zh_Hant');
      expect(languageFor('zh', countryCode: 'TW'), 'zh_Hant');
    }
    if (languages.containsKey('zh')) expect(languageFor('zh', countryCode: 'CN'), 'zh');
    // Makine çevirisi dilleri yer tutucuları korur
    for (final l in languages.keys) {
      final s = t('"{0}" silinsin mi?', 'Delete "{0}"?', ['XP']);
      app.languageOverride = l;
      expect(t('"{0}" silinsin mi?', 'Delete "{0}"?', ['XP']).contains('XP'), isTrue, reason: '$l: $s');
    }
  });

  test('canlı çeviri (translate.googleapis.com) yardımcıları', () {
    // Uç noktanın gerçek yanıt biçimi: cümle parçaları + satır sonları
    const body = '[[["Ayarlar\\n","Settings\\n",null,null,10],["Yeni VM","New VM",null,null,10]],null,"en"]';
    expect(parseGtx(body), 'Ayarlar\nYeni VM');
    final b = batches(['a' * 1000, 'b' * 900, 'c']);
    expect(b.length, 2);
    expect(b.expand((x) => x).length, 3);
    expect(samePlaceholders('Delete "{0}"?', '„{0}“ löschen?'), isTrue);
    expect(samePlaceholders('{0} of {1}', '{0} von'), isFalse);
    expect(googleCode('he'), 'iw');
    expect(googleCode('zh', countryCode: 'TW'), 'zh-TW');
    expect(googleCode('yi'), 'yi');
    // Canlı tablo yüklenince o dil kullanılır
    liveTable
      ..clear()
      ..['Settings'] = 'סעטטינגס';
    liveLanguage = 'yi';
    app.languageOverride = 'yi';
    expect(t('Ayarlar', 'Settings'), 'סעטטינגס');
    expect(isRtl(app.lang), isTrue);
    liveLanguage = null;
    liveTable.clear();
  });
}
