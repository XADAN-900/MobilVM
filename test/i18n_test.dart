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

  test('çeviri tabloları (translate.googleapis.com)', () {
    // Derlemede uç noktaya ulaşılabildiyse her dilde "Settings" çevrilmiş olmalı
    for (final l in languages.keys.where((l) => l != 'en')) {
      app.languageOverride = l;
      expect(t('Ayarlar', 'Settings'), isNotEmpty, reason: l);
    }
    if (languages.containsKey('de')) {
      app.languageOverride = 'de';
      expect(t('Ayarlar', 'Settings'), isNot('Settings'));
      expect(t('"{0}" silinsin mi?', 'Delete "{0}"?', ['XP']), contains('XP'));
    }
    if (languages.containsKey('ar')) {
      app.languageOverride = 'ar';
      expect(rtlLanguages.contains(app.lang), isTrue);
    }
    // Tablo yoksa Türkçe koddaki yedeğe düşer
    app.languageOverride = 'tr';
    expect(t('Ayarlar', 'Settings'), isNotEmpty);
    expect(osById('linux64').label, isNotEmpty);
  });

  test('telefon dili eşleme', () {
    if (languages.containsKey('tr')) expect(languageFor('tr'), 'tr');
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
