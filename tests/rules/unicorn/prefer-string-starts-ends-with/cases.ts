declare const text: string;
declare const maybe: string | undefined;
declare const nullable: string | null;
declare const unknown: any;
declare const list: string[];
declare const search: string;
declare const object: { text?: string };
declare function read(): string;
declare function log(...all: unknown[]): string;

// Regular expressions.
export const regexps = [
  /^foo/.test(text), /foo$/.test(text), /^ñ 😀/.test(text), /'$/.test(text), /^"\n/.test(text), /^foo/i.test(text), /^foo$/.test(text),
  /^/.test(text), /$/.test(text), /^foo/g.test(text), /foo$/y.test(text), /^foo/y.test(text), /^foo\//.test(text), /^foo/m.test(text),
  /^foo/.test(maybe!), /^foo/.test(maybe as string), /^foo/.test(nullable!), /^foo/.test(unknown), /foo$/.test(unknown), /^foo/.test(5 as never),
  // @ts-ignore
  /^foo/.test(maybe), /^foo/.test(nullable), /^foo/.test(list), /^foo/.test(list[0]), /^foo/.test(null), /^foo/.test(object.text), /^foo/.test(5),
  (/^foo/).test(text), (/^foo/).test((text)), /^foo/.test((text)), /^foo/.test(text + 'a'), /^foo/.test((text + 'a')), (/^foo/).test(text + 'a'),
  /^foo/.test(`a${text}`), /^foo/.test(text.trim()), /^foo/.test(read()), /^foo/.test(text ? 'a' : text), /^foo/.test(object?.text!),
  /^foo/.test(object?.text as string), /^foo/.test(maybe?.trim() as string), /^foo/?.test(text), /^foo/.test?.(text), /^foo/['test'](text),
  /^foo/.test(unknown ?? 'a'), /^foo/.test(unknown || 'a'), /^foo/.test(await unknown), /^foo/.test(unknown.a.b()), /^foo/.test((log(), unknown)),
  /^foo/.test(unknown ? 1 : unknown), /^foo/.test(new unknown()), /^foo/.test(new unknown), /^foo/.test(unknown as string), /^foo/.test(-unknown),
  !/^foo/.test(text), /^foo/ /* one */ .test(/* two */ text /* three */), /^foo/.test(/* two */ unknown), /^foo/.test({ a: text }.a), typeof/^foo/.test(text),
];
/^foo/.test(unknown)`a`;
(/^foo/.test(unknown))`a`;
/^foo/.test(text)`a`;

// indexOf().
export const indexes = [
  text.indexOf('ñ 😀') === 0, text.indexOf(search) == 0, text.indexOf('a') !== 0, text.indexOf('a') != 0, 0 === text.indexOf('a'),
  text.indexOf('a') === -1, text.indexOf('a') > 0, text.indexOf('a', 0) === 0, text?.indexOf('a') === 0, maybe?.indexOf('a') === 0,
  text.indexOf(unknown) === 0, unknown.indexOf('a') === 0, list.indexOf('a') === 0, (text + 'a').indexOf('b') === 0, (text + 'a').indexOf('b') !== 0,
  text.indexOf(/* one */ 'a') === 0, text.indexOf((/* one */ 'a')) === 0, text.indexOf('a') === /* one */ 0, maybe!.indexOf('a') === 0,
  text.indexOf('a') === 0 === true, (text.indexOf('a')) === (0), text.indexOf('a') === 0.0, text.indexOf('a') === 0n as never, text.indexOf(text ? 'a' : 'b') === 0,
];

// slice().
export const slices = [
  text.slice(0, 3) === 'foo', text.slice(0, 2) === 'foo', text.slice(0, 5) === 'ñ 😀', text.slice(0, 4) === 'ñ 😀', text.slice(-3) === 'foo',
  text.slice(-2) === 'foo', text.slice(-4) !== 'ñ 😀', 'foo' === text.slice(0, 3), 'foo' != text.slice(-3), text.slice(0, search.length) === search,
  search === text.slice(0, search.length), text.slice(-search.length) === search, text.slice(1, 3) === 'fo', text.slice(3) === 'foo',
  read().slice(0, 3) === 'foo', 'foo' === read().slice(0, 3), 'foo' !== read().slice(-3), text.slice(0, 0) === '', text.slice(-0) === '',
  text.slice(0) === 'foo', unknown.slice(0, 3) === 'foo', list.slice(0, 1) === unknown, text.slice(0, 3) === unknown, text?.slice(0, 3) === 'foo',
  text.slice(0, 'foo'.length) === 'foo', text.slice(-'foo'.length) === 'foo', text.slice(0, 3) === text.slice(0, 3), text.slice(-3, 3) === 'foo',
  text.slice(/* one */ 0, 3) === 'foo', (/* one */ text).slice(0, 3) === (/* two */ 'foo'), (text + 'a').slice(0, 3) !== 'foo', text.slice(0, 3) > 'foo',
  text.slice(-(3)) === 'foo', text.slice(0, (search).length) === (search), text.slice(0, 3.0) === `foo`, text.slice(...[0, 3]) === 'foo',
];
const known = 'foo';
const other = known;
export const constants = [text.slice(0, 3) === known, text.slice(-3) === other, text.slice(-other.length) === other, /^foo/.test(known), known.indexOf('f') === 0];
log(text)
text.indexOf('a') !== 0
log(text)
;(text + 'a').indexOf('a') === 0
log(text)
0 === (text + 'a').indexOf('a')
export function* keywords(value: unknown): Generator<unknown> {
  if (value) return/^foo/.test(text);
  if (text) return/^foo/.test(value as any);
  yield/foo$/.test(unknown);
  yield(0) === text.indexOf('a');
  for (const x of/^foo/.test(text) ? [1] : []) log(x);
  throw/^foo/.test(text);
}
export function generic<T extends string, U extends string | number>(t: T, u: U, prefix: 'a' | 'b') {
  // @ts-ignore
  return [/^foo/.test(t), /^foo/.test(u), t.indexOf('a') === 0, t.slice(0, 3) === 'foo', t.slice(0, prefix.length) === prefix, prefix.slice(0, 1) === 'a'];
}
