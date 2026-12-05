#!/usr/bin/env python3
"""
Strata VM çeviri hattı.

  i18n/keys.json        : İngilizce anahtarlar (sıra korunur)
  i18n/human/<dil>.json : elle yapılmış çeviriler (tr, de, fr, es, pt, ru, ar) — her zaman önceliklidir
  i18n/auto/<dil>.json  : makine çevirisi önbelleği (CI doldurur ve depoya geri yazar)

  python3 scripts/i18n_build.py              -> lib/l10n.dart üretir (ağ kullanmaz)
  python3 scripts/i18n_build.py --translate  -> eksik metinleri Google Çeviri ile ~100 dile çevirir, sonra üretir

Kodda t('Türkçe', 'English') ile yazılan yeni metinler otomatik bulunur ve keys.json'a eklenir.
Ağ yoksa ya da çeviri servisi yanıt vermezse derleme bozulmaz: o diller İngilizceye düşer.
"""
import json, pathlib, re, sys, time, urllib.parse, urllib.request, html
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
I18N = ROOT / 'i18n'
HUMAN = ['tr', 'de', 'fr', 'es', 'pt', 'ru', 'ar']

# (uygulama kodu, Google kodu, yerel ad, sağdan sola)
LANGS = [
    ('af', 'af', 'Afrikaans', False), ('am', 'am', 'አማርኛ', False), ('as', 'as', 'অসমীয়া', False),
    ('az', 'az', 'Azərbaycan', False), ('be', 'be', 'Беларуская', False), ('bg', 'bg', 'Български', False),
    ('bn', 'bn', 'বাংলা', False), ('bs', 'bs', 'Bosanski', False), ('ca', 'ca', 'Català', False),
    ('ckb', 'ckb', 'کوردیی ناوەندی', True), ('cs', 'cs', 'Čeština', False), ('cy', 'cy', 'Cymraeg', False),
    ('da', 'da', 'Dansk', False), ('el', 'el', 'Ελληνικά', False), ('et', 'et', 'Eesti', False),
    ('eu', 'eu', 'Euskara', False), ('fa', 'fa', 'فارسی', True), ('fi', 'fi', 'Suomi', False),
    ('fil', 'tl', 'Filipino', False), ('fy', 'fy', 'Frysk', False), ('ga', 'ga', 'Gaeilge', False),
    ('gd', 'gd', 'Gàidhlig', False), ('gl', 'gl', 'Galego', False), ('gu', 'gu', 'ગુજરાતી', False),
    ('ha', 'ha', 'Hausa', False), ('he', 'iw', 'עברית', True), ('hi', 'hi', 'हिन्दी', False),
    ('hr', 'hr', 'Hrvatski', False), ('hu', 'hu', 'Magyar', False), ('hy', 'hy', 'Հայերեն', False),
    ('id', 'id', 'Bahasa Indonesia', False), ('ig', 'ig', 'Igbo', False), ('is', 'is', 'Íslenska', False),
    ('it', 'it', 'Italiano', False), ('ja', 'ja', '日本語', False), ('jv', 'jw', 'Basa Jawa', False),
    ('ka', 'ka', 'ქართული', False), ('kk', 'kk', 'Қазақ тілі', False), ('km', 'km', 'ខ្មែរ', False),
    ('kn', 'kn', 'ಕನ್ನಡ', False), ('ko', 'ko', '한국어', False), ('ku', 'ku', 'Kurdî', False),
    ('ky', 'ky', 'Кыргызча', False), ('lb', 'lb', 'Lëtzebuergesch', False), ('lo', 'lo', 'ລາວ', False),
    ('lt', 'lt', 'Lietuvių', False), ('lv', 'lv', 'Latviešu', False), ('mg', 'mg', 'Malagasy', False),
    ('mi', 'mi', 'Māori', False), ('mk', 'mk', 'Македонски', False), ('ml', 'ml', 'മലയാളം', False),
    ('mn', 'mn', 'Монгол', False), ('mr', 'mr', 'मराठी', False), ('ms', 'ms', 'Bahasa Melayu', False),
    ('mt', 'mt', 'Malti', False), ('my', 'my', 'မြန်မာ', False), ('nb', 'no', 'Norsk', False),
    ('ne', 'ne', 'नेपाली', False), ('nl', 'nl', 'Nederlands', False), ('ny', 'ny', 'Chichewa', False),
    ('or', 'or', 'ଓଡ଼ିଆ', False), ('pa', 'pa', 'ਪੰਜਾਬੀ', False), ('pl', 'pl', 'Polski', False),
    ('ps', 'ps', 'پښتو', True), ('ro', 'ro', 'Română', False), ('rw', 'rw', 'Kinyarwanda', False),
    ('sd', 'sd', 'سنڌي', True), ('si', 'si', 'සිංහල', False), ('sk', 'sk', 'Slovenčina', False),
    ('sl', 'sl', 'Slovenščina', False), ('sn', 'sn', 'chiShona', False), ('so', 'so', 'Soomaali', False),
    ('sq', 'sq', 'Shqip', False), ('sr', 'sr', 'Српски', False), ('st', 'st', 'Sesotho', False),
    ('sv', 'sv', 'Svenska', False), ('sw', 'sw', 'Kiswahili', False), ('ta', 'ta', 'தமிழ்', False),
    ('te', 'te', 'తెలుగు', False), ('tg', 'tg', 'Тоҷикӣ', False), ('th', 'th', 'ไทย', False),
    ('tk', 'tk', 'Türkmen', False), ('tt', 'tt', 'Татар', False), ('ug', 'ug', 'ئۇيغۇرچە', True),
    ('uk', 'uk', 'Українська', False), ('ur', 'ur', 'اردو', True), ('uz', 'uz', 'Oʻzbek', False),
    ('vi', 'vi', 'Tiếng Việt', False), ('xh', 'xh', 'isiXhosa', False), ('yo', 'yo', 'Yorùbá', False),
    ('zh', 'zh-CN', '简体中文', False), ('zh_Hant', 'zh-TW', '繁體中文', False), ('zu', 'zu', 'isiZulu', False),
]
BASE_NAMES = {'en': 'English', 'de': 'Deutsch', 'fr': 'Français', 'es': 'Español', 'pt': 'Português',
              'ru': 'Русский', 'tr': 'Türkçe', 'ar': 'العربية'}
RTL = {'ar'} | {c for c, _, _, r in LANGS if r}


# ------------------------------------------------------------------ anahtarları koddan topla

def parse_literal(src, i):
    val, raw = '', ''
    while True:
        while i < len(src) and src[i] in ' \n\t':
            i += 1
        rawflag = False
        if src[i] == 'r' and src[i + 1] in '\'"':
            rawflag = True
            i += 1
        if i >= len(src) or src[i] not in '\'"':
            break
        q = src[i]; j = i + 1; out = ''
        while src[j] != q:
            c = src[j]
            if c == '\\' and not rawflag:
                n = src[j + 1]
                out += {'n': '\n', 't': '\t', '\\': '\\', "'": "'", '"': '"', '$': '$'}.get(n, n)
                j += 2
                continue
            out += c; j += 1
        raw += src[i:j + 1]; val += out; i = j + 1
    return val, raw, i


def code_pairs():
    """Koddaki t('tr', 'en') çiftleri: {en: tr}."""
    out = {}
    for f in sorted((ROOT / 'lib').rglob('*.dart')):
        if f.name == 'l10n.dart':
            continue
        src = f.read_text()
        for m in re.finditer(r'(?<![A-Za-z0-9_.])t\(', src):
            try:
                tr, rtr, i = parse_literal(src, m.end())
                while src[i] in ' \n\t':
                    i += 1
                if src[i] != ',' or not rtr:
                    continue
                en, ren, i = parse_literal(src, i + 1)
            except IndexError:
                continue
            if ren and '$' not in ren.replace('\\$', ''):
                out.setdefault(en, tr)
    return out


# ------------------------------------------------------------------ Google Çeviri (anahtarsız uç nokta)

PH = re.compile(r'\{\d+\}')


def _get(url, data=None):
    req = urllib.request.Request(url, data=data, headers={
        'User-Agent': 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124 Safari/537.36',
        'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8'})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read().decode('utf-8')


def gtx(text, tl):
    """translate.googleapis.com 'gtx' istemcisi: JSON döner, satır sonlarını korur."""
    url = 'https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=%s&dt=t' % tl
    for attempt in range(4):
        try:
            body = _get(url, urllib.parse.urlencode({'q': text}).encode())
            data = json.loads(body)
            return ''.join(seg[0] for seg in data[0] if seg and seg[0])
        except Exception as e:  # 429 / ağ: bekle ve yeniden dene
            last = e
            time.sleep(2 + attempt * 3)
    raise last


def translate_one(text, tl):
    # Yer tutucuları ({0}) ve satır sonlarını koru
    out = gtx(text, tl).strip()
    if sorted(PH.findall(out)) != sorted(PH.findall(text)):
        return None
    if text.count('\n') != out.count('\n'):
        out = out.replace('\r', '')
        if text.count('\n') != out.count('\n'):
            return None
    return out


def translate_batch(items, tl):
    """Satır satır toplu çeviri; satır sayısı tutmazsa tek tek."""
    res = {}
    single = [s for s in items if '\n' in s]
    lines = [s for s in items if '\n' not in s]
    chunk, size = [], 0
    chunks = []
    for s in lines:
        if chunk and size + len(s) > 1800:
            chunks.append(chunk); chunk, size = [], 0
        chunk.append(s); size += len(s) + 1
    if chunk:
        chunks.append(chunk)
    for ch in chunks:
        try:
            out = gtx('\n'.join(ch), tl).split('\n')
        except Exception:
            out = []
        if len(out) == len(ch):
            for src, dst in zip(ch, out):
                dst = dst.strip()
                if dst and sorted(PH.findall(dst)) == sorted(PH.findall(src)):
                    res[src] = dst
                else:
                    single.append(src)
        else:
            single.extend(ch)
    for s in single:
        try:
            d = translate_one(s, tl)
            if d:
                res[s] = d
        except Exception:
            pass
    return res


# ------------------------------------------------------------------ ana akış

def load(path):
    try:
        return json.loads(path.read_text())
    except FileNotFoundError:
        return {}


def dq(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$').replace('\n', '\\n') + "'"


def main():
    translate = '--translate' in sys.argv
    keys = json.loads((I18N / 'keys.json').read_text())
    pairs = code_pairs()
    added = [k for k in pairs if k not in keys]
    keys += added
    (I18N / 'keys.json').write_text(json.dumps(keys, ensure_ascii=False, indent=1) + '\n')
    tr = load(I18N / 'human' / 'tr.json')
    for k, v in pairs.items():
        tr.setdefault(k, v)
    (I18N / 'human' / 'tr.json').write_text(json.dumps(tr, ensure_ascii=False, indent=1) + '\n')

    human = {L: load(I18N / 'human' / f'{L}.json') for L in HUMAN}
    human['tr'] = tr
    auto = {c: load(I18N / 'auto' / f'{c}.json') for c, _, _, _ in LANGS}

    if translate:
        (I18N / 'auto').mkdir(parents=True, exist_ok=True)

        def work(lang):
            code, gcode = lang[0], lang[1]
            todo = [k for k in keys if k not in auto[code]]
            if not todo:
                return code, 0
            try:
                got = translate_batch(todo, gcode)
            except Exception as e:
                print(f'  {code}: atlandı ({e})')
                return code, 0
            auto[code].update(got)
            (I18N / 'auto' / f'{code}.json').write_text(
                json.dumps({k: auto[code][k] for k in keys if k in auto[code]}, ensure_ascii=False, indent=1) + '\n')
            return code, len(got)

        # Önce servis erişilebilir mi?
        try:
            probe = gtx('Settings', 'de')
            print(f'çeviri servisi hazır (Settings -> {probe})')
            with ThreadPoolExecutor(6) as ex:
                for code, n in ex.map(work, LANGS):
                    if n:
                        print(f'  {code}: {n} yeni çeviri')
        except Exception as e:
            print(f'UYARI: çeviri servisine ulaşılamadı ({e}); mevcut önbellekle devam')

    # lib/l10n.dart
    lines = ['// OTOMATİK ÜRETİLDİ (scripts/i18n_build.py) — elle düzenleme.',
             '// tr, de, fr, es, pt, ru, ar elle çevrildi; diğer diller makine çevirisi (i18n/auto).',
             '// ignore_for_file: lines_longer_than_80_chars', '',
             'const Map<String, Map<String, String>> translations = {']
    names = dict(BASE_NAMES)
    tables = [(L, human[L]) for L in HUMAN]
    complete = []
    for code, _, native, _ in LANGS:
        table = auto[code]
        # Yarım kalmış bir dil (servis kesildi) gösterilmez: en az %90'ı çevrilmiş olmalı
        if sum(1 for k in keys if k in table) < 0.9 * len(keys):
            continue
        tables.append((code, table))
        names[code] = native
        complete.append(code)
    for L, table in tables:
        lines.append(f"  '{L}': {{")
        for k in keys:
            # Elle çevrilen dillerde aynı kalan kelimeler de (ör. "Kernel") yazılır: denetim eksiksizliği arar
            if k in table and (table[k] != k or L in HUMAN):
                lines.append(f'    {dq(k)}: {dq(table[k])},')
        lines.append('  },')
    lines.append('};')
    lines.append('')
    lines.append('/// Arayüz dilleri: kod -> kendi dilindeki adı.')
    lines.append('const Map<String, String> languageNames = {')
    for c, n in names.items():
        lines.append(f'  {dq(c)}: {dq(n)},')
    lines.append('};')
    lines.append('')
    lines.append('/// Elle çevrilen diller (diğerleri makine çevirisi).')
    lines.append('const Set<String> humanLanguages = {' + ', '.join(dq(c) for c in ['en'] + HUMAN) + '};')
    lines.append('')
    lines.append('/// Sağdan sola yazılan diller.')
    lines.append('const Set<String> rtlLanguageCodes = {' + ', '.join(dq(c) for c in sorted(RTL)) + '};')
    (ROOT / 'lib' / 'l10n.dart').write_text('\n'.join(lines) + '\n')
    print(f'{len(keys)} metin ({len(added)} yeni), {len(names)} dil: ' + ' '.join(names))


if __name__ == '__main__':
    main()
