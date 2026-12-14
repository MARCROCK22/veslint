// Reported.
export const a1 = /\d+(\d*)/;
export const a2 = /(?:!\d+|"([^"]*)")(\d*)/;
export const a3 = /a+(a?)b*/;
export const a4 = /a+(a+)/;
export const a5 = /a*(?:a|(a{2,5}))/;
export const a6 = /(a*)a+/;
export const a7 = /(\w*)\d{2}/;
export const a8 = /(\w+)\d+/;
export const a9 = /(?:a+)(?:(a*)|b)/;
export const a10 = /(?<=(a*)a+)b/;
export const a11 = /(^[\s\S]*)a+/;
export const a12 = /<!--\[if\s*([^\]>]*)\]?\s*/;
export const a13 = /\s+((?:\s*a)?b)/;
export const a14 = /a+(?:(a*))/;
export const a15 = /(?:ab+)+(b*c?)/;
export const a16 = /(?:[^a]|(?:ab))*(b*)/;
export const a17 = /(?:\w+\s*)+(\w*)/i;
export const a18 = /([a-z]+?)a{2,}/;
export const a19 = /([\q{aa|b}]+)a+/v;
export const a20 = /(\w+)(?:\1|a+)/;
export const a21 = new RegExp('\\d+(\\d*)');
export const a22 = /(?:|b)+(b*)/;
// Not reported.
export const b1 = /a+a+/;
export const b2 = /(a+a+)/;
export const b3 = /(a+a+)b+/;
export const b4 = /^(a*)a?$/;
export const b5 = /(a+)b+/;
