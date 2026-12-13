declare const text: string;
declare const pattern: RegExp;
declare const word: string;
declare function get(): string;
// Reported and fixed.
if (text.match(/a/)) {}
if (pattern.exec(text)) {}
if (!text.match(pattern)) {}
export const a1 = Boolean(text.match(/a/i));
export const a2 = text.match(/a/) ? 1 : 2;
export const a3 = text.match(/a/) !== null;
export const a4 = text.match(/a/) === null;
export const a5 = pattern.exec(text) === null;
export const a6 = pattern.exec(text) /* a */ !== /* b */ null;
export const a7 = (pattern.exec(text)) === (null);
while (text.match(/a/) && pattern.exec(text)) {}
do {} while (text.match( /a/, ) || word);
for (; pattern.exec(text);) {}
export const a8 = !(text /* c */ .match(/* d */ /a/ /* e */));
// Reported, not fixed.
if (text.match(word)) {}
if (get().match(/a/)) {}
if (text.match(new RegExp(get()))) {}
if (text.match('a')) {}
// Not reported.
if (text.match(/a/g)) {}
export const b1 = text.match(/a/);
export const b2 = pattern.exec(text)?.[0];
export const b3 = text.match(/a/) == null;
export const b4 = null === text.match(/a/);
export const b5 = !!text?.match(/a/);
export const b6 = text.match(/a/) ?? word;
export const b7 = Boolean(1 as unknown as string, );
declare const other: { exec(a: string): boolean };
if (other.exec(text)) {}
