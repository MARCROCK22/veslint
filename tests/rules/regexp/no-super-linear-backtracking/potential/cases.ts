// Reported.
export const a1 = /\w*\d*/;
export const a2 = /a*a*/g;
export const a3 = /(?:a+)+/;
export const a4 = /\s*a*\s*/;
export const used = 'abc'.replace(/a*a*/g, '');
export const tested = /a+a+/.test('abc');
