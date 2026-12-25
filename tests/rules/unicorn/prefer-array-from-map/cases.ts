declare const iterable: Iterable<number>;
declare const array: string[];
declare const map: Map<string, number>;
declare function use(...values: unknown[]): void;

// `Array.from(…).map(…)`
use(Array.from(iterable).map(value => value * 2));
use(Array.from(iterable, ).map((value, index) => value * index, ));
use(Array.from({ length: 3 }).map((_, index) => ({ index })));
use(Array.from(iterable).map(({ toFixed: ñ }) => ñ('😀' as never), null));
use((Array.from(iterable)).map(value => value * 2));
use((Array.from(iterable).map)(value => value * 2));
use((Array.from(iterable).map(value => value * 2)));
use(Array.from(iterable).map((value => value * 2)));
use(Array.from((iterable)).map(value => value * 2));
use(Array.from(iterable)/* keep */.map(value => value * 2));
use(Array.from(iterable /* keep */).map(value => value * 2));
use(Array.from(/* keep */ iterable).map(value => value * 2));
use(Array.from(iterable).map(/* keep */ value => value * 2));
use(Array.from(iterable).map(value => value * 2 /* keep */));
use(
  Array.from(iterable)
    .map(value => value * 2)
    .filter(Boolean),
);
use(Array.from(iterable).map(value => [value]).flat());
use(Array.from(iterable).map(value => [value]).flat(1));
use(Array.from(iterable).map(value => [value]).flat(2));
use(Array.from(iterable).map(value => [value]).flat(1.0));
use(Array.from(iterable).map(value => [value])?.flat());
use(Array.from(iterable).map(value => [value])!.flat());

// Not reported.
use(Array.from<number>(iterable).map(value => value * 2));
use(Array.from(iterable).map<number>(value => value * 2));
use(Array.from(iterable).map(String));
use(Array.from(iterable).map(function (value) { return value * 2; }));
use(Array.from(iterable).map((value, index, values) => values));
use(Array.from(iterable).map((...values) => values));
use(Array.from(iterable, value => value).map(value => value * 2));
use(Array.from(...[iterable] as [Iterable<number>]).map(value => value * 2));
use(Array.from(iterable)?.map(value => value * 2));
use(Array.from?.(iterable).map(value => value * 2));
use(Array?.from(iterable).map(value => value * 2));
use(Array['from'](iterable).map(value => value * 2));
use(globalThis.Array.from(iterable).map(value => value * 2));
{
  const Array = { from: (value: unknown) => [value] };
  use(Array.from(iterable).map(value => value));
}

// Loops.
{
  const a = [];
  for (const element of iterable) a.push(element * 2);
  const b: number[] = [];
  for (const element of (iterable)) {
    b.push(element * 2);
  }
  let c: Array<{ ñ: number }>=[];
  for (let element of iterable) { c.push({ ñ: element }); }
  const d = [];
  for (const [index, element] of array.entries()) d.push(`${index}${element}😀`);
  const e = [];
  for (const [index, element] of array.entries()) e[index] = element.trim();
  const f = [];
  for (const [key, value] of map.entries()) f.push(key + value);
  const g: number[] = [];
  for (const [key, value] of map.entries()) g[key as never] = value;
  const h = [];
  for (const [index, element] of (array).entries()) h.push((index, element));
  const i = [];
  for (const element of iterable) i.push((element, 1));
  const j = [];
  for (const [index, element] of [1, 2].entries()) j.push(element);
  const k: unknown[] = [];
  for (const element of iterable) k.push(element as unknown);
  const l = [];
  for (const [index, element] of array.entries()) l[index] = (element);
  use(a, b, c, d, e, f, g, h, i, j, k, l);
}
{
  const read: unknown[] = [];
  for (const element of iterable) read.push(use(() => 1, element));
  const nested: unknown[] = [];
  function reader() { return nested; }
  for (const element of iterable) nested.push(use(element));
  const later: unknown[] = [];
  for (const element of iterable) later.push(use(element));
  const after = () => later;
  use(read, reader, after);
}
{
  const same = [];
  for (const element of iterable) same.push(element);
  const a: unknown[] = [];
  for (const element of iterable) a.push(a.length);
  const b: number[] = [];
  for (const element of b) b.push(element + 1);
  const c = [];
  for (const element of iterable) c.push(eval('element'));
  const d = [];
  for (const element of iterable) { d.push(element + 1); use(element); }
  const e = [];
  // keep
  for (const element of iterable) e.push(element + 1);
  const f = [];
  for (const element of iterable) f.push(element + /* keep */ 1);
  const g = [];
  for (const [element] of [[1]]) g.push(element + 1);
  const h = [];
  for (const [index, element] of iterable as Iterable<[number, number]>) h.push(index + element);
  const i: string[] = [];
  for (const [index, element] of array.entries()) i[index] += element;
  const j: string[] = [];
  for (const [index, element] of array.entries()) j[0] = element;
  const k: Record<string, string> | string[] = [];
  for (const [index, element] of array.entries()) k.index = element;
  const l = [];
  for (const element of iterable) l.push((element as number) = 1);
  const m = [];
  for (let element of iterable) m.push(element = 1);
  use(same, a, b, c, d, e, f, g, h, i, j, k, l, m);
}
function* generator() {
  const a: unknown[] = [];
  for (const element of iterable) a.push(yield element);
  use(a);
}
async function asynchronous() {
  const a = [];
  for (const element of iterable) a.push(await element);
  const b = [];
  for await (const element of iterable) b.push(element * 2);
  use(a, b);
}
export const exported = [];
for (const element of iterable) exported.push(element * 2);
function shadowed(Array: unknown) {
  const a = [];
  for (const element of iterable) a.push(element * 2);
  use(a, Array);
}
for (let result = [], other = 1; other < 2; other++) use(result);
use(generator, asynchronous, shadowed);
