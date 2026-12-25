declare const s: string, flags: string;
// Reported, with a suggestion.
/a/;
/a/gi;
/𐐀/;
/a/ as RegExp;
new RegExp('a');
new RegExp('a',);
new RegExp('a', );
new RegExp('a' /* comment */);
RegExp('a');
RegExp?.('a');
new RegExp('a', 'g');
new RegExp('a', "g");
new RegExp('a', '');
new RegExp('a', `g`);
new RegExp('a', `${'g'}i`);
new RegExp('a', '\x67');
new globalThis.RegExp('a');
new RegExp(`a`);
new RegExp(/a/);
new RegExp(('a'), ('g'));
new RegExp<string>('a');
const constant = 'a';
new RegExp(constant);
// Reported, without a suggestion: the pattern is not valid with the flag, or not known.
/\a/;
/a{/;
/[\-]\_/;
new RegExp('\\a');
new RegExp(s);
new RegExp;
new RegExp();
new RegExp(s, 'g');
new RegExp('a', 'g' as string);
new RegExp('a', <any>'g');
new RegExp('a', 'g'!);
new RegExp('a', 'g' + 'i');
const constantFlags = 'g';
new RegExp('a', constantFlags);
{
  const constantFlags = 'u';
  new RegExp('a', constantFlags);
  const inner = '\\a';
  new RegExp(inner);
}
// Not reported.
/a/u;
/a/v;
/a/giu;
new RegExp('a', 'u');
new RegExp('a', 'v');
new RegExp('a', `u`);
new RegExp('a', 'u' as string);
new RegExp('a', flags);
new RegExp(...['a']);
new RegExp('a', ...['g']);
function shadowed(RegExp: any) {
  new RegExp('a');
}
new (window as any).RegExp('a');
'a'.match('a');
export { shadowed };
