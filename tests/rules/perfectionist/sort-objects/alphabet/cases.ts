// The custom alphabet has lone surrogates: a name is compared UTF-16 unit by UTF-16 unit, so an
// emoji (\ud83d\ude00) is at the place of its lead, and a pair of the alphabet is none of its units.
export const emoji = { a: 1, '😀': 2, v: 3, '🍏': 4, x: 5, z: 6 };
export const sameLead = { '😀b': 1, '😀z': 2, '😁': 3, '😀': 4, w: 5 };
export const pair = { '𝒶': 1, b: 2, w: 3, '𝒷': 4, v: 5, '𠮷': 6 };
export const accents = { 'à': 1, 'è': 2, 'é': 3, _: 4, '-': 5, 'ñ': 6, a: 7 };
export const unknown = { q: 1, '漢': 2, r: 3, z: 4, '': 5 };
export const escaped = { '\ud83d': 1, '\ude00': 2, '\udcb6': 3, '\ud835': 4, z: 5, a: 6 };
export const sorted = { z: 1, y: 2, x: 3, '😀': 4, w: 5, v: 6, b: 7, a: 8, '🍏': 9 };
