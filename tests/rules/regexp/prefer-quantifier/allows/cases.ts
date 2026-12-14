// Reported.
export const a1 = /\d\d/;
export const a2 = /aaa/;
export const a3 = /::::/;
export const a4 = /  x/;
export const a5 = /\p{L}\p{L}/u;
export const a6 = /...x/s;
export const a7 = /\w\w\W\W\s\s\s/;
export const a8 = /(?:aaaa|\d\d\d)b/;
export const a9 = /éé/;
export const a10 = /\x61aa/;
export const a11 = new RegExp('\\d\\d\\d');
export const a12 = new RegExp('\\d' + '\\d');
export const a13 = /\p{Script=Greek}\p{Script=Greek}\P{L}\P{L}/u;
export const a14 = /👍👍/u;
// Not reported.
export const b1 = /aa1111::/;
export const b2 = /\d\D\p{L}\P{L}/u;
export const b3 = /:::/;
export const b4 = /a+a+/;
export const b5 = /[aaa]/;
export const b6 = /\p{L}\p{gc=L}/u;
export const b7 = /👍👍/;
