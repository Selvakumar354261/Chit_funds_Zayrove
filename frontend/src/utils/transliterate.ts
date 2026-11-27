/**
 * Rough English → Tamil script conversion for people's names ("selva" → "செல்வா").
 *
 * Same rules as the mobile app (mobile/lib/transliterate.dart) so both give the same result.
 * Romanised Tamil is ambiguous (t/d, l/ழ/ள, n/ன/ண), so this is only a starting point:
 * the member form pre-fills the Tamil name with it and the user can correct it.
 */
export const toTamil = (input: string) => input.split(/\s+/).map(word).join(" ");

const special: Record<string, string> = { sri: "ஸ்ரீ", shri: "ஸ்ரீ", sree: "ஸ்ரீ" };

// vowel: [independent letter, sign after a consonant]
const vowels: Record<string, [string, string]> = {
  aa: ["ஆ", "ா"],
  ai: ["ஐ", "ை"],
  au: ["ஔ", "ௌ"],
  ee: ["ஈ", "ீ"],
  ii: ["ஈ", "ீ"],
  oo: ["ஊ", "ூ"],
  uu: ["ஊ", "ூ"],
  ae: ["ஏ", "ே"],
  oa: ["ஓ", "ோ"],
  a: ["அ", ""],
  i: ["இ", "ி"],
  u: ["உ", "ு"],
  e: ["எ", "ெ"],
  o: ["ஒ", "ொ"],
};

const consonants: Record<string, string> = {
  ksh: "க்ஷ",
  sh: "ஷ",
  ch: "ச",
  th: "த",
  dh: "த",
  zh: "ழ",
  kh: "க",
  gh: "க",
  ph: "ப",
  bh: "ப",
  rr: "ற",
  k: "க",
  c: "க",
  q: "க",
  g: "க",
  j: "ஜ",
  z: "ஜ",
  t: "ட",
  d: "ட",
  p: "ப",
  b: "ப",
  f: "ப",
  m: "ம",
  y: "ய",
  r: "ர",
  l: "ல",
  v: "வ",
  w: "வ",
  h: "ஹ",
  x: "க்ஸ",
};

const PULLI = "்";
const isVowel = (c: string | undefined) => !!c && "aeiou".includes(c);

function match(s: string, i: number, keys: string[]): string | null {
  let best: string | null = null;
  for (const k of keys) if (s.startsWith(k, i) && (best === null || k.length > best.length)) best = k;
  return best;
}

/** True when position j starts exactly one consonant sound followed by a vowel or the end. */
function singleConsonantAfter(s: string, j: number): boolean {
  if (j >= s.length || isVowel(s[j])) return false;
  let len = 1;
  for (const c of ["sh", "th", "dh", "ch", "zh", "kh", "gh", "ph", "bh"]) if (s.startsWith(c, j)) len = 2;
  const k = j + len;
  return k >= s.length || isVowel(s[k]);
}

function word(w: string): string {
  if (!w.trim()) return w;
  const s = w.toLowerCase();
  if (special[s]) return special[s];

  let out = "";
  let i = 0;
  let afterConsonant = false; // last output was a bare consonant waiting for a vowel
  const vowelKeys = Object.keys(vowels);
  const consonantKeys = Object.keys(consonants);

  while (i < s.length) {
    // ---- vowels
    const v = match(s, i, vowelKeys);
    if (v !== null) {
      const [indep, baseSign] = vowels[v];
      let sign = baseSign;
      const atEnd = i + v.length === s.length;
      if (afterConsonant) {
        // a name-final short "a" is usually long: selva → செல்வா
        if (v === "a" && atEnd && i > 1) sign = "ா";
        // "e" before a single consonant is usually long: suresh → சுரேஷ், devi → தேவி (selva keeps ெ)
        if (v === "e" && singleConsonantAfter(s, i + 1)) sign = "ே";
        out += sign;
      } else {
        out += indep;
      }
      afterConsonant = false;
      i += v.length;
      continue;
    }

    // ---- consonants
    const ch = s[i];
    if (!/[a-z]/.test(ch)) {
      if (afterConsonant) out += PULLI;
      out += w[i]; // keep dots, digits etc.
      afterConsonant = false;
      i++;
      continue;
    }

    let letter: string;
    let len = 1;
    if (ch === "n") {
      const next = s[i + 1] ?? "";
      if (next === "g") letter = "ங"; // ganga → கங்கா
      else if (i === 0 || next === "t" || next === "d") letter = "ந"; // nandhini, senthil
      else letter = "ன"; // murugan
    } else if (ch === "s") {
      if (s.startsWith("sh", i)) {
        letter = "ஷ";
        len = 2;
      } else {
        // s before a consonant / at the end sounds like ஸ (test → டெஸ்ட்), else ச (selva)
        letter = (i + 1 >= s.length || !isVowel(s[i + 1])) && i > 0 ? "ஸ" : "ச";
      }
    } else if (i === 0 && (ch === "t" || ch === "d") && !s.startsWith("th") && !s.startsWith("dh")) {
      letter = "த"; // names starting with d/t: devi → தேவி, dinesh, tamil
    } else {
      const c = match(s, i, consonantKeys)!;
      letter = consonants[c];
      len = c.length;
    }

    if (afterConsonant) out += PULLI;
    out += letter;
    afterConsonant = true;
    i += len;
  }
  if (afterConsonant) out += PULLI;
  return out;
}
