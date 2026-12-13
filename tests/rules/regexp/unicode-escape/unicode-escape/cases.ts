export const a1 = /\u0041/u;
export const a2 = /\u{41}/u;
export const a3 = /[\u0041-\u{5a}]/v;
export const a4 = /\u{1f44d}/u;
export const a5 = /\ud83d\udc4d/u;
export const a6 = /\u{000041}/u;
export const a7 = /\uABCD\u{ABCD}/u;
export const a8 = new RegExp('\\u0041\\u{41}', 'u');
export const a9 = /\u0000\u{0}/u;
export const a10 = /\ud83d/u;
// Not reported.
export const b1 = /\u0041/;
export const b2 = /\x41\cA\0A/u;
export const b3 = /\u{41}/;
