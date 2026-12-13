// Reported.
export const a1 = /(?=ba*)/;
export const a2 = /(?=(?:a|b|abc*))/;
export const a3 = /(?=(?:a|b|abc+))/;
export const a4 = /(?=(?:a|b|abc{4,9}))/;
export const a5 = /(?<!a?b)/;
export const a6 = /(?<=[a-c]*c|(?:b{2,}|c))/;
export const a7 = new RegExp('(?=ba*)');
export const a8 = /(?!a+?)/;
// Not reported.
export const b1 = /(?=(a*))/;
export const b2 = /(?=a{3})/;
export const b3 = /(?=a*b)/;
export const b4 = /(?<=(a+)*b)/;
export const b5 = /(?=(?:a(b))*)/;
