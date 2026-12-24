// The keys that are array indexes come first; an empty match; a template whose match is in an escape.
export const a1 = 'b 1 2';
export const a2 = 'b';
export const a3 = 'xyz';
export const a4 = '🦄🦄';
export const a5 = '';
export const b1 = `\x31 1`;
export const b2 = `\u{31}`;
export const b3 = `\n\nn`;
export const b4 = `a\
nn`;
export const b5 = `🦄\🦄n`;
