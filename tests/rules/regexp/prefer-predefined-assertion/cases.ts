// Reported.
export const a1 = /a(?=\W)/;
export const a2 = /a(?!\w)/;
export const a3 = /(?<!\w)a/;
export const a4 = /(?<=\W)a/;
export const a5 = /a(?=\w)/;
export const a6 = /(?<!\W)a/;
export const a7 = /a(?!\W)b/;
export const a8 = /a+(?!\w)(?:\s|bc+)+/;
export const a9 = /(?!.)(?![^\n\r\u2028\u2029])/;
export const a10 = /(?<!.)(?<![\s\S])/;
export const a11 = /(?<!.)(?<![\s\S])/m;
export const a12 = /(?![^])/s;
export const a13 = /(?!.)/s;
export const a14 = /-(?=[\w])/;
export const a15 = /-(?![^\w])x/;
export const a16 = /-(?=[\w--\W])/v;
export const a17 = new RegExp('a(?!\\w)');
// Not reported.
export const b1 = /a(?!b)/;
export const b2 = /a(?=\W)?(?=.)/;
export const b3 = /(?:\s|b)(?=\w)/;
export const b4 = /a(?!\W)/;
export const b5 = /(?=.)/;
export const b6 = /(?![\q{ab}\s\S])/v;
