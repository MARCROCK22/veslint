declare const text: string;
declare const maybe: string | undefined;
declare const unknown: any;
declare const pattern: RegExp;
declare const either: string | RegExp;
declare const optional: { text: string; regexp: RegExp } | undefined;
declare const object: { match(value: RegExp): boolean; exec(value: string): boolean; search(value: RegExp): number };
declare function log(...all: unknown[]): void;
declare function getPattern(): RegExp;

// exec().
if (/a/.exec(text)) log('ñ 😀', /a/.exec(text));
if (!pattern.exec(text) && /a/g.exec(text)) log();
while (/a/y.exec(text)) log();
const known = /a/;
const global = /a/g;
const copy = new RegExp('a', 'i');
export const exec = [
  Boolean(known.exec(text)), !!global.exec(text), copy.exec(text) ? 1 : 2, !getPattern().exec(text), !unknown.exec(text),
  !object.exec(text), !/a/.exec(unknown), !/a/.exec(maybe!), !known.exec(5 as never), !/a/.exec(String(5)), known.exec(text) && 1,
  !(known.exec(text) || known.exec(text)), !/a/.exec([] as never), !/a/.exec(pattern as never), !optional?.regexp.exec(text),
  !(/a/).exec((text)), !/a/.exec?.(text), !/a/['exec'](text), !(/a/ as RegExp).exec(text), !new RegExp('a', 'y').exec(text),
];

// match().
if (text.match(/a/)) log(text.match(/a/));
if (text.match(known) || text.match(global) || text.match(copy)) log();
export const match = [
  !text.match(pattern), !text.match('a'), !text.match(either), !unknown.match(/a/), !unknown.match(unknown), !object.match(/a/),
  !text.trim().match(/a/), !(text + 'b').match(/a/), !(log(), text).match(/a/), !text.match((log(), /a/)), !maybe?.match(/a/),
  !(maybe ?? '').match(/a/), !(optional?.text)!.match(/a/), !(optional?.text as string).match(/a/), !text.match(new RegExp(text)),
  !text.match(/* one */ /a/ /* two */), !text /* one */ .match(/a/), !text.match({ a: /a/ }.a), !`a${text}`.match(/a/),
];
for (; text.match(/a/); ) log();
do log(); while (text.match(/a/));

// search().
export const search = [
  text.search(/a/) !== -1, text.search(/a/) != -1, text.search(/a/) > -1, text.search(/a/) >= 0, text.search(/a/) === -1,
  text.search(/a/) == -1, text.search(/a/) < 0, text.search(/a/) > 0, text.search(/a/) !== 0, -1 !== text.search(/a/),
  text.search(pattern) !== -1, text.search(known) === -1, text.search(/a/g) !== -1, text.search(/a/y) !== -1, text.search('a') !== -1,
  (text.search(/a/)) !== -1, (text).search(/a/) === -1, text.search(/a/) /* one */ !== -1, text.search(/* one */ /a/) !== -1,
  unknown.search(/a/) !== -1, object.search(/a/) !== -1, (optional?.text)!.search(/a/) !== -1, text.search({ a: /a/ }.a) === -1,
  typeof (text.search(/a/) === -1), !(text.search(/a/) === -1), text.search(/a/) !== - 1,
];
log(text)
text.search(/a/) !== -1
log(text)
text.search(/a/) === -1
export function keywords() {
  if (text) return text.search(/a/) === -1;
  if (maybe) return(text).search(/a/) === -1;
  return typeof text.match(/a/) ? 1 : !text.match(/a/);
}

// The length of the match.
if (text.match(/a/)!.length) log();
if (text.match(/a/)?.length) log();
if (text.match(/a/)?.length! > 0) log();
if ((text.match(/a/) as string[]).length > 0) log();
if (unknown.match(/a/).length > 0) log();
if (unknown.match(/a/)?.length > 0) log();
if (unknown.match(/a/).length) log();
if ((unknown.match(/a/)?.length) > 0 && /a/.exec(unknown).length) log();
if (!unknown.match(/a/).length) log();
if (!(unknown.match(/a/).length > 0)) log();
if (!Boolean(unknown.match(/a/).length || text)) log();
if (Boolean(unknown.match(/a/).length)) log();
if (unknown.match(/a/).length > 1) log();
if (unknown.match(/a/).length /* one */ > 0) log();
if (unknown.match(/a/) /* one */ .length) log();
if (unknown.match(/a/).length >= 0) log();
export const length = unknown.match(/a/).length > 0;

// Types.
type Text = string;
interface Pattern extends RegExp { extra: string }
class Custom extends RegExp {}
declare const alias: Text, extended: Pattern, custom: Custom, never: never, literal: 'a' | 'b', union: string | number;
declare const template: `a${string}`, nullable: string | null, array: string[], both: string & { brand: true };
export function generic<T extends string, U, P extends RegExp>(t: T, u: U, p: P) {
  // @ts-ignore
  return [!t.match(p), !p.exec(t), !u.match(/a/), !/a/.exec(u), !p.exec(u)];
}
export const types = [
  !alias.match(extended), !custom.exec(alias), !literal.match(/a/), !template.match(/a/), !both.match(/a/),
  // @ts-ignore
  !/a/.exec(never), !/a/.exec(union), !/a/.exec(nullable), !/a/.exec(array), !array.match(/a/), !alias.match(never),
  // @ts-ignore
  !/a/.exec(null), !/a/.exec(undefined), !/a/.exec(void 0), !/a/.exec(5n), !/a/.exec(Symbol.iterator), !/a/.exec({}),
  // @ts-ignore
  !/a/.exec(text ? text : 5), !/a/.exec(text ? 'a' : 'b'), !/a/.exec((5, text)), !/a/.exec(Math.PI), !/a/.exec(array[0]),
  // @ts-ignore
  !text.match(text ? /a/ : /b/), !text.match(text ? /a/ : 'b'), !text.match(null), !text.match(either as RegExp),
];
export function annotated(a: string, b: RegExp, c: string | RegExp, d: Array<string>, e: 'a', f: 5, g: string & Text, h?: string) {
  // @ts-ignore
  return [!b.exec(a), !b.exec(c), !b.exec(d), !b.exec(e), !b.exec(f), !b.exec(g), !b.exec(h), !a.match(b), !a.match(c), !a.match(d)];
}
const { destructured } = { destructured: 'a' };
const chain = destructured;
let changed: any = /a/;
changed = 'a';
export const variables = [!known.exec(destructured), !known.exec(chain), !changed.exec(text), !text.match(changed)];
