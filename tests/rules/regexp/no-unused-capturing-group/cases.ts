// Reported.
export const a1 = '2000-12-31'.replace(/(\d{4})-(\d{2})-(\d{2})/, 'Date');
export const a2 = '2000-12-31'.replace(/(\d{4})-(\d{2})-(\d{2})/, '$1/$2');
export const a3 = '2000-12-31'.replace(/(\d{4})-(\d{2})-(\d{2})/, (_m, _y, m) => `${m}`);
export const a4 = /(?<y>\d{4})-(?<m>\d{2})/.test('2000-12');
export const a5 = '2000-12-31'.search(/(\d{4})/);
export const a6 = /(\d{4})-(\d{2})/.exec('2000-12')?.[2];
const named = /(?<y>\d{4})-(?<m>\d{2})/.exec('2000-12')!;
export const a7 = named.groups!.m;
export const a8 = new RegExp('(a)').test('a');
export const a9 = /(a(b))(?:c)(d)/.test('abcd');
// Not reported.
export const b1 = 'a,b'.split(/(,)/);
export const b2 = /(a)\1/.test('aa');
export const b3 = /(a)/;
export const b4 = '2000-12-31'.match(/(\d{4})-(\d{2})/);
