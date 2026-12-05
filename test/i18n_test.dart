import 'package:flutter_test/flutter_test.dart';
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
}
