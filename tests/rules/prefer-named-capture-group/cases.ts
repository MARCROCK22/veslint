declare const s: string;
// Reported: literals.
/(a)/;
/(a)(?:b)(?<c>c)(d)/u;
/((a)b)/g;
/(temp1)(temp20)temp3/;
/ñ𐐀([𐐀-𐐁])/u;
/[(a)](\(b)/;
/(?=(a))(?<!(b))(c)?|(d)/v;
s.replace(/(a)/g, '$1');
/(a)/ as RegExp;
// Reported: calls of the global RegExp.
new RegExp('(a)');
RegExp('(a)(b)');
new RegExp(`(a)`);
new RegExp('(a)', 'u');
new RegExp("(\\d)");
new RegExp(`(\\d)`);
new RegExp(`(${1})`);
new RegExp(String.raw`(a)\d`);
new RegExp('(' + 'a)');
new RegExp(/(a)/);
new RegExp(/(a)/, 'g');
new globalThis.RegExp('ñ𐐀(a)');
RegExp?.('(a)');
new RegExp('(a)' as string);
new RegExp(('(a)'));
new RegExp(<string>'(a)');
new RegExp('(a)'!);
new RegExp('(a)' satisfies string);
new RegExp(`
(a)`);
const { RegExp: R } = globalThis;
new R('(a)');
// Not reported: the flags do not allow it, it is not a pattern, or it is not static.
new RegExp('(a)\\u{', 'u');
new RegExp('(', 'g');
new RegExp('[(a)&&&]', 'v');
new RegExp('(a)', 'uv');
new RegExp(s);
const pattern = '(a)';
new RegExp(pattern);
new RegExp(...['(a)']);
new RegExp();
new RegExp('');
new RegExp;
/(?<name>a)(?:b)(?=c)/;
/\(a\)[(]/;
function shadowed(RegExp: any) {
  new RegExp('(a)');
}
window.RegExp('(a)');
type T = `(a)`;
enum E {
  A = '(a)',
}
export { R, shadowed, T, E };
