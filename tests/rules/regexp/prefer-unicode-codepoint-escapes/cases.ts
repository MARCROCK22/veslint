// Reported.
export const a1 = /\ud83d\udc4d/u;
export const a2 = /[\uD83D\uDC4D]/v;
export const a3 = /\ud83D\udc4d+/u;
export const a4 = new RegExp('\\ud83d\\udc4d', 'u');
export const a5 = /[\ud83d\udc4d-\ud83d\udc4f]/u;
// Not reported.
export const b1 = /\ud83d\udc4d/;
export const b2 = /👍\u{1f44d}/u;
export const b3 = /\ud83d/u;
export const b4 = new RegExp('\ud83d\udc4d', 'u');
