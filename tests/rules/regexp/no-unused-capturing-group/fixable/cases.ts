// Reported and fixed.
export const a1 = '2000-12-31'.replace(/(\d{4})-(\d{2})-(\d{2})/, 'Date');
export const a2 = /(a(b))(c)\3/.test('abcc');
export const a3 = new RegExp('(a)|(b)').test('a');
// Not reported.
export const b1 = /(?<y>\d{4})-(?<m>\d{2})/.test('2000-12');
