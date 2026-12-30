import { SafetyKind } from '@prisma/client';
import { BET, BETTING, DRUGS_AND_WEAPONS, LAY, MONEY, SELLING, SWEARS, THREATS } from './word-lists';

/** The words the panel's list starts with; they count as betting there. */
export const DEFAULT_WORDS = ['satta', 'jua', 'betting'];

export interface WordRules {
  betting: boolean;
  abuse: boolean;
  illegal: boolean;
  words: string[];
}

export interface Caught {
  kind: Extract<SafetyKind, 'betting' | 'abuse' | 'illegal' | 'word'>;
  /** What was found, as the list has it. */
  match: string;
}

const LETTERS: Record<string, string> = { ي: 'ی', ى: 'ی', ك: 'ک', ہ: 'ه', ة: 'ه', ۃ: 'ه', ھ: 'ه', أ: 'ا', إ: 'ا', آ: 'ا', ؤ: 'و', ئ: 'ی' };
const DIGITS: Record<string, string> = { 0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't' };

const plain = (s: string) =>
  s
    .normalize('NFKC')
    .toLowerCase()
    // Arabic vowel marks, tatweel and invisible characters.
    .replace(/[\u064B-\u065F\u0670\u0640\u00AD\u200B-\u200F\u2060\uFEFF]/g, '')
    .replace(/[يىكہةۃھأإآؤئ]/g, (c) => LETTERS[c])
    .replace(/(?<=\p{L})@(?=\p{L})/gu, 'a')
    .replace(/(?<=\p{L})\$(?=\p{L})/gu, 's');

const wordsOf = (s: string) => plain(s).match(/[\p{L}\p{M}\p{N}]+/gu) ?? [];

/** Every way one written word may be meant: "sattttaa" and "s4tta" are "satta" too. */
function forms(word: string): Set<string> {
  const all = new Set<string>([word]);
  if (/\p{L}/u.test(word) && /\d/.test(word)) all.add(word.replace(/[013457]/g, (d) => DIGITS[d]));
  for (const w of [...all]) {
    if (!/(\p{L})\1\1/u.test(w)) continue;
    all.add(w.replace(/(\p{L})\1{2,}/gu, '$1$1'));
    all.add(w.replace(/(\p{L})\1{2,}/gu, '$1'));
  }
  return all;
}

type Text = Set<string>[];

function read(text: string): Text {
  const words = wordsOf(text);
  const out: Text = words.map(forms);
  // "s a t t a" and "s.a.t.t.a": letters written one by one are also one word.
  for (let i = 0; i < words.length; i++) {
    let j = i;
    while (j < words.length && /^\p{L}\p{M}*$/u.test(words[j])) j++;
    if (j - i >= 3) out.push(new Set(), forms(words.slice(i, j).join('')));
    i = Math.max(i, j - 1);
  }
  return out;
}

const compiled = new Map<string, string[]>();
function parts(entry: string): string[] {
  let p = compiled.get(entry);
  if (!p) compiled.set(entry, (p = wordsOf(entry)));
  return p;
}

/** Where [entry] starts in the text, or -1. */
function find(text: Text, entry: string, from = 0): number {
  const p = parts(entry);
  if (!p.length) return -1;
  for (let i = from; i + p.length <= text.length; i++) if (p.every((w, k) => text[i + k].has(w))) return i;
  return -1;
}

const first = (text: Text, entries: string[]) => entries.find((e) => find(text, e) >= 0);

function places(text: Text, entries: string[]): { at: number; entry: string }[] {
  const out: { at: number; entry: string }[] = [];
  for (const entry of entries) for (let i = find(text, entry); i >= 0; i = find(text, entry, i + 1)) out.push({ at: i, entry });
  return out;
}

/** An entry of [a] with an entry of [b] at most [within] words away. */
function near(text: Text, a: string[], b: string[], within: number): string | undefined {
  const others = places(text, b);
  return places(text, a).find((x) => others.some((y) => x.at !== y.at && Math.abs(x.at - y.at) <= within))?.entry;
}

/** [isPrivate]: a chat between two people, where only swearing is let through. */
export function checkText(text: string, rules: WordRules, isPrivate = false): Caught | null {
  const t = read(text);
  if (!t.length) return null;

  const own = first(t, rules.words);
  if (own) return { kind: DEFAULT_WORDS.includes(own.toLowerCase()) ? 'betting' : 'word', match: own };
  if (rules.betting) {
    const m = first(t, BETTING) ?? near(t, BET, LAY, 3) ?? near(t, BET, MONEY, 2);
    if (m) return { kind: 'betting', match: m };
  }
  if (rules.illegal) {
    const m = near(t, DRUGS_AND_WEAPONS, SELLING, 6);
    if (m) return { kind: 'illegal', match: m };
  }
  if (rules.abuse) {
    const m = first(t, THREATS) ?? (isPrivate ? undefined : first(t, SWEARS));
    if (m) return { kind: 'abuse', match: m };
  }
  return null;
}
