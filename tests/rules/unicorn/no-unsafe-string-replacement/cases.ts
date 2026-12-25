declare const text: string;
declare const maybe: string | undefined;
declare const unknown: any;
declare const value: string;
declare const element: HTMLElement;
declare const callback: (match: string) => string;
declare const either: string | ((match: string) => string);
declare const callable: { (match: string): string; extra: string };
declare const router: { replace(from: string, to: string): void; replaceAll(from: string, to: string): void };
declare const list: string[];
declare function make(): (match: string) => string;
declare function read(): string;
function named(match: string) {
  return match;
}
class Named {}
const arrow = (match: string) => match;
const alias = arrow;
let changed: any = (match: string) => match;
changed = value;
const constant = 'ñ 😀';
const object = { a: 1 };
const custom = { toString() { return '$&'; } };

export const reported = [
  text.replace('a', value), text.replaceAll('ñ 😀', value), text.replace(/a/g, `${value}`), text.replace('a', 'a' + value), text?.replace('a', value),
  text.replace?.('a', value), maybe!.replace('a', value), unknown.replace('a', value), read().replace('a', read()), text.replace('a', constant),
  text.replace('a', unknown), text.replace('a', either as string), text.replace('a', value as string), text.replace('a', (value)), text.replace('a', value!),
  text.replace('a', String.raw`a${value}`), text.replace('a', '$'.repeat(3)), text.replace('a', value.repeat(3)), text.replace('a', 'a'['repeat'](3)),
  text.replace('a', 'a'.repeat?.(3)), text.replace('a', text ? 'a' : 'b'), text.replace('a', changed), text.replace('a', list[0]!),
  text.replace('a', JSON.stringify(value)), text.replace('a', make as never), text.replace('a', 'a'.concat('b')), text.replace('a', String(5)),
  // @ts-ignore
  text.replace('a', 5), text.replace('a', null), text.replace('a', undefined), text.replace('a', custom), text.replace('a', { ...object }),
  // @ts-ignore
  text.replace('a', { ['a']: 1 }), text.replace('a', { __proto__: null }), text.replace('a', { get a() { return 1; } }), text.replace('a', { 'valueOf': 1 }),
  // @ts-ignore
  text.replace('a', []), text.replace('a', /a/), text.replace('a', new Named()), text.replace('a', Function), text.replace('a', either),
];
export const allowed = [
  text.replace('a', 'b'), text.replace('a', `b`), text.replace('a', '$&'), text.replace('a', String.raw`\$&`), text.replace('a', 'a'.repeat(3)),
  text.replace('a', `a`.repeat(value.length)), text.replace('a', ('a' as string).repeat(3)), text.replace('a', () => value), text.replace('a', function () { return value; }),
  text.replace('a', named), text.replace('a', arrow), text.replace('a', alias), text.replace('a', callback), text.replace('a', callable), text.replace('a', make()),
  text.replace('a', String), text.replace('a', (match) => match as string), text.replace('a', arrow as any), text.replace('a', 'b' as string), text.replace('a', Named as any),
  // @ts-ignore
  text.replace('a', {}), text.replace('a', { a: 1, 'b': value, 3: 4 }), text.replace('a', object), text.replace('a', object as any),
  text.replace('a'), text.replace(...list), text.replace('a', ...list), text['replace']('a', value), text.concat('a', value),
];
export const receivers = [
  router.replace('a', value), router.replaceAll('a', value), element.classList.replace('a', value), unknown.classList.replace('a', value),
  // @ts-ignore
  ({ replace: read }).replace('a', value), list.replace('a', value), (5).replace('a', value), new Date().replace('a', value), location.replace('a', value),
  new String('a').replace('a', value), `a`.replace('a', value), (text + 'a').replace('a', value), list.join().replace('a', value), list[0]?.replace('a', value),
];
export function typed(
  a: string, b: String, c: DOMTokenList, d: { replace(x: string, y: string): string }, e: string | number, f: Function, g: () => string, h?: () => string,
) {
  // @ts-ignore
  return [a.replace('a', b), b.replace('a', a), c.replace('a', a), d.replace('a', a), e.replace('a', a), a.replace('a', f), a.replace('a', g), a.replace('a', h)];
}
export function generic<T extends string, F extends (match: string) => string>(t: T, f: F) {
  return [t.replace('a', t), t.replace('a', f)];
}
export function captured() {
  let own: any = (match: string) => match;
  let typedOwn: string | (() => string) = () => 'a';
  function write() {
    own = value;
    typedOwn = value;
  }
  write();
  // @ts-ignore
  return [text.replace('a', own), text.replace('a', typedOwn)];
}
// The upstream case v58, whose DOMTokenList needs the DOM library.
export function change(own: string | DOMTokenList, replacement: string) {
  if (typeof own !== 'string') {
    own.replace('old', replacement);
  }
}
export function shadowed(String: { raw(...all: unknown[]): string }) {
  return text.replace('a', String.raw`a`);
}
/** @param {(match: string) => string} documented */
export function jsdoc(documented: any, /** @type {function(string): string} */ other: any) {
  return [text.replace('a', documented), text.replace('a', other)];
}
