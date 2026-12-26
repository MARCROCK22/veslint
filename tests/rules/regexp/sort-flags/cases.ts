// Reported.
export const a1 = /a/mi;
export const a2 = /a/yusmig;
export const a3 = new RegExp('a', 'mi');
export const a4 = new RegExp("a", "ug");
export const a5 = new RegExp('[', 'mi');
export const a6 = new RegExp(String(a1), 'gd');
const flags = 'mi';
export const a7 = new RegExp('a', flags);
export const a8 = RegExp('a', 'vi');
export const a9 = new RegExp(/a/.source, 'mi');
export const a10 = new RegExp(/b/mi);
export const a11 = new RegExp('a', 'zxgg');
// Not reported.
export const b1 = /a/dgimsuy;
export const b2 = new RegExp('a', 'gi');
export const b3 = new RegExp('a', `mi`);
export const b4 = new RegExp('a', 'm' + 'i');
export const b5 = new RegExp('a');
// Half of a surrogate pair is one character.
export const c1 = new RegExp('a', '\ud83d');
export const c2 = new RegExp('a', '\ud83dg');
export const c3 = new RegExp('a', '\ud83e\ud83d');
export const c4 = new RegExp('a', '\ude00\ud83d');
