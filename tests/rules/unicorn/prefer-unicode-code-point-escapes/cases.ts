// Strings
export const a = '\xA9 \u00A9 \u{A9}';
export const b = "\uD83D\uDE00 \ud83d\ude00 \uD83D \uDE00";
export const c = '\uD83D\u0041 \uD83Dx \uDE00\uD83D';
export const short = '\u0000 \u00001 \u0008 \u0009 \u000A \u000B \u000C \u000D \u0022 \u0027 \u002F \u005C \u0060';
export const hexShort = '\x00 \x0A \x0D \x1B \x7F';
export const printable = '\x41 \u0041 \x20 \x7E \u007E \u007F';
export const escaped = '\\u00A9 \\\u00A9 \\\\xA9';
export const continued = 'a\
\u00A9';
export const other = '\n\t\é\😀\u00E9';
export const typed = ('\u00A9' as string)!;
export type Mark = '\u00A9' | `\xA9`;
export enum Marks { A = '\u00A9', '\u00AE' = 1 }
import x from './\u00E9.js';
export const { '\u00E9': y } = { '\u00E9': x };

// Templates
export const t = `\xA9 ${a}\u00A9 ${`\uD83D\uDE00`} \u0041 \u000A`;
export const tagged = String.raw`\u00A9 ${'\u00A9'}`;
export const literalType: `\u00A9${string}` = `\u00A9`;

// Regular expressions with a Unicode flag
export const r1 = /\u00A9\xA9\cA\x41\u0041/u;
export const r2 = /[\uD83D\uDE00]\uD83D\uDE00/u;
export const r3 = /[\x41-\x5A[\xA9]]\xA9/v;
export const r4 = /\uD83D[\uD83D]/u;
export const r5 = /\u{1F600}/u;
export const r6 = /[\cA-\cz]\\cA\\\cA/gu;
export const r7 = /\//u;

// Without one
export const n1 = /\u00A9/;
export const n2 = /\u{A9}/;
export const n3 = /[\u{A9}]\xA9/gi;
export const n4 = /\xA9\-/;
export const n5 = /\xA9{/;
export const n6 = /\u{110000}/;
export const n7 = /[[\xA9]\xA9]/;
export const n8 = /abc\d/;
export const n9 = /\u{}\xg1/;
export const n10 = /\cé\c1\xA9/;
export const n11 = /é\u00E9/;
