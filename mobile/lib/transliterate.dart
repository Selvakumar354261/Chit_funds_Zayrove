/// Rough English → Tamil script conversion for people's names ("selva" → "செல்வா").
///
/// Romanised Tamil is ambiguous (t/d, l/ழ/ள, n/ன/ண), so this is only a starting
/// point: the member form pre-fills the Tamil name with it and the user can correct it.
String toTamil(String input) => input.split(RegExp(r'(\s+)')).map(_word).join(' ');

const _special = {'sri': 'ஸ்ரீ', 'shri': 'ஸ்ரீ', 'sree': 'ஸ்ரீ'};

// vowel: (independent letter, sign after a consonant)
const _vowels = <String, (String, String)>{
  'aa': ('ஆ', 'ா'),
  'ai': ('ஐ', 'ை'),
  'au': ('ஔ', 'ௌ'),
  'ee': ('ஈ', 'ீ'),
  'ii': ('ஈ', 'ீ'),
  'oo': ('ஊ', 'ூ'),
  'uu': ('ஊ', 'ூ'),
  'ae': ('ஏ', 'ே'),
  'oa': ('ஓ', 'ோ'),
  'a': ('அ', ''),
  'i': ('இ', 'ி'),
  'u': ('உ', 'ு'),
  'e': ('எ', 'ெ'),
  'o': ('ஒ', 'ொ'),
};

const _consonants = <String, String>{
  'ksh': 'க்ஷ',
  'sh': 'ஷ',
  'ch': 'ச',
  'th': 'த',
  'dh': 'த',
  'zh': 'ழ',
  'kh': 'க',
  'gh': 'க',
  'ph': 'ப',
  'bh': 'ப',
  'rr': 'ற',
  'k': 'க',
  'c': 'க',
  'q': 'க',
  'g': 'க',
  'j': 'ஜ',
  'z': 'ஜ',
  't': 'ட',
  'd': 'ட',
  'p': 'ப',
  'b': 'ப',
  'f': 'ப',
  'm': 'ம',
  'y': 'ய',
  'r': 'ர',
  'l': 'ல',
  'v': 'வ',
  'w': 'வ',
  'h': 'ஹ',
  'x': 'க்ஸ',
};

const _pulli = '்';

String _word(String w) {
  if (w.trim().isEmpty) return w;
  final s = w.toLowerCase();
  if (_special.containsKey(s)) return _special[s]!;

  final out = StringBuffer();
  var i = 0;
  var afterConsonant = false; // last output was a bare consonant waiting for a vowel

  bool isVowelAt(int j) => j < s.length && 'aeiou'.contains(s[j]);

  while (i < s.length) {
    // ---- vowels
    final v = _match(s, i, _vowels.keys);
    if (v != null) {
      var (indep, sign) = _vowels[v]!;
      final atEnd = i + v.length == s.length;
      if (afterConsonant) {
        // a name-final short "a" is usually long: selva → செல்வா
        if (v == 'a' && atEnd && i > 1) sign = 'ா';
        // "e" before a single consonant is usually long: suresh → சுரேஷ், devi → தேவி (selva keeps ெ)
        if (v == 'e' && _singleConsonantAfter(s, i + 1)) sign = 'ே';
        out.write(sign);
      } else {
        out.write(indep);
      }
      afterConsonant = false;
      i += v.length;
      continue;
    }

    // ---- consonants
    final ch = s[i];
    if (!RegExp(r'[a-z]').hasMatch(ch)) {
      if (afterConsonant) out.write(_pulli);
      out.write(w[i]); // keep dots, digits etc.
      afterConsonant = false;
      i++;
      continue;
    }

    String letter;
    var len = 1;
    if (ch == 'n') {
      final next = i + 1 < s.length ? s[i + 1] : '';
      if (next == 'g') {
        letter = 'ங'; // ganga → கங்கா
      } else if (i == 0 || next == 't' || next == 'd') {
        letter = 'ந'; // nandhini, senthil
      } else {
        letter = 'ன'; // murugan
      }
    } else if (ch == 's') {
      if (s.startsWith('sh', i)) {
        letter = 'ஷ';
        len = 2;
      } else {
        // s before a consonant / at the end sounds like ஸ (test → டெஸ்ட்), else ச (selva)
        letter = (i + 1 >= s.length || !isVowelAt(i + 1)) && i > 0 ? 'ஸ' : 'ச';
      }
    } else if (i == 0 && (ch == 't' || ch == 'd') && !s.startsWith('th') && !s.startsWith('dh')) {
      letter = 'த'; // names starting with d/t: devi → தேவி, dinesh, tamil
    } else {
      final c = _match(s, i, _consonants.keys)!;
      letter = _consonants[c]!;
      len = c.length;
    }

    if (afterConsonant) out.write(_pulli);
    out.write(letter);
    afterConsonant = true;
    i += len;
  }
  if (afterConsonant) out.write(_pulli);
  return out.toString();
}

/// True when position j starts exactly one consonant sound followed by a vowel or the end.
bool _singleConsonantAfter(String s, int j) {
  if (j >= s.length || 'aeiou'.contains(s[j])) return false;
  var len = 1;
  for (final c in ['sh', 'th', 'dh', 'ch', 'zh', 'kh', 'gh', 'ph', 'bh']) {
    if (s.startsWith(c, j)) len = 2;
  }
  final k = j + len;
  return k >= s.length || 'aeiou'.contains(s[k]);
}

String? _match(String s, int i, Iterable<String> keys) {
  String? best;
  for (final k in keys) {
    if (s.startsWith(k, i) && (best == null || k.length > best.length)) best = k;
  }
  return best;
}
