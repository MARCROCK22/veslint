declare const stream: AsyncIterable<number>;
declare const text: string;
declare const numbers: number[];
declare const tuple: readonly [1, 'a', true, null, undefined, 2n];
declare const objects: { id: number }[];
declare const promises: Promise<number>[];
declare const anything: any;
declare const mixed: string | readonly boolean[];
declare function load(value: unknown): Promise<string>;
declare function use(...values: unknown[]): void;
enum Letter { A = 'a', B = 'b' }
declare const letters: Letter[];
declare const letter: Letter;
declare const template: `a${string}`;
declare const upper: Uppercase<string>;
declare const symbols: symbol[];
declare const one: unique symbol;

async function direct() {
  const result = [];
  for await (const element of stream) result.push(element);
  const typed: number[] = [];
  for await (const element of stream) {
    typed.push(element);
  }
  let written: Array<number>   =   [];
  for await (let element of (stream)) { written.push(element); }
  use(result, typed, written);
}

async function mapped() {
  const result = [];
  for await (const element of stream) result.push(await load(element));
  const ñ: string[] = [];
  for await (const element of stream) ñ.push(await (load(element), load('😀')));
  const objectsOf = [];
  for await (const element of stream) objectsOf.push(await { element });
  const notAwaited = [];
  for await (const element of stream) notAwaited.push(load(element));
  const twice = [];
  for await (const element of stream) twice.push(await load(await load(element)));
  use(result, ñ, objectsOf, notAwaited, twice);
}

async function sync() {
  const a = [];
  for (const element of text) a.push(await load(element));
  const b = [];
  for (const element of numbers) b.push(await load(element));
  const c = [];
  for (const element of tuple) c.push(await load(element));
  const d = [];
  for (const element of objects) d.push(await load(element));
  const e = [];
  for (const element of promises) e.push(await element);
  const f = [];
  for (const element of anything) f.push(await load(element));
  const g = [];
  for (const element of mixed) g.push(await load(element));
  const h = [];
  for (const element of 'text') h.push(await load(element));
  const i = [];
  for (const element of [1, 'a', null, , -1n]) i.push(await load(element));
  const j = [];
  for (const element of [1, {}]) j.push(await load(element));
  const k = [];
  for (const element of [1, ...numbers]) k.push(await load(element));
  const l = [];
  for (const element of letters) l.push(await load(element));
  const m = [];
  for (const element of letter) m.push(await load(element));
  const n = [];
  for (const element of template) n.push(await load(element));
  const o = [];
  for (const element of upper) o.push(await load(element));
  const p = [];
  for (const element of symbols) p.push(await load(element));
  const q = [];
  for (const element of [one]) q.push(await load(element));
  const r = [];
  for (const element of numbers.map(value => value + 1)) r.push(await load(element));
  const s = [];
  for (const element of numbers as unknown as string) s.push(await load(element));
  const t = [];
  for (const element of text!) t.push(element);
  use(a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t);
}

async function locals<T extends string, U extends readonly number[]>(generic: T, list: U) {
  const values = [1, 2, 3];
  const a = [];
  for (const element of values) a.push(await load(element));
  const shared = [1, 2, 3];
  shared.push(4);
  const b = [];
  for (const element of shared) b.push(await load(element));
  let changing = [1, 2, 3];
  const c = [];
  for (const element of changing) c.push(await load(element));
  const constant = 'text';
  const d = [];
  for (const element of constant) d.push(await load(element));
  let string = 'text';
  const e = [];
  for (const element of string) e.push(await load(element));
  const f = [];
  for (const element of generic) f.push(await load(element));
  const g = [];
  for (const element of list) g.push(await load(element));
  use(a, b, c, d, e, f, g, string);
}

async function rejected() {
  const a = [];
  for await (const a of stream) a.toFixed();
  const b = [];
  for await (const element of b as unknown as AsyncIterable<number>) b.push(element);
  const c = [];
  for await (const [element] of stream as unknown as AsyncIterable<[number]>) c.push(element);
  const d: unknown[] = [];
  const read = () => d;
  for await (const element of stream) d.push(element);
  const e = [];
  for await (const element of stream) { e.push(element); use(element); }
  const f = [];
  for await (const element of stream) f.push(element, element);
  const g = [], h = [];
  for await (const element of stream) h.push(element);
  const i = [1];
  for await (const element of stream) i.push(element);
  const j = [];
  for await (const element of stream) j.unshift(element);
  const k = [];
  use(k);
  for await (const element of stream) k.push(element);
  const l = [];
  for await (const element of stream) l?.push(element);
  const m = [];
  for await (const element of stream) m.push(await eval('m'));
  const n: unknown[] = [];
  for await (const element of stream) n.push(await load(n));
  const o = [];
  // keep
  for await (const element of stream) o.push(element);
  const p = [];
  for await (const element of stream) p.push(/* keep */ element);
  const q = [];
  for await (const element of (/* keep */ stream)) q.push(element);
  let element = 1;
  const r = [];
  for await (element of stream) r.push(element);
  const s = [];
  for await (var hoisted of stream) s.push(hoisted);
  const t = [];
  for await (const element of stream) t.push(await ((element as number) = 1));
  const u = [];
  for await (let element of stream) u.push(await (element = 1));
  use(read, b, c, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, a);
}

async function shadowed(Array: unknown) {
  const a = [];
  for await (const element of stream) a.push(element);
  use(a, Array);
}

export const published = [];
for await (const element of stream) published.push(element);
const exported = [];
for await (const element of stream) exported.push(element);
const typeOnly = [];
for await (const element of stream) typeOnly.push(element);
const local = [];
for await (const element of stream) local.push(element);
use(local);
export { exported };
export type { typeOnly };
use(direct, mapped, sync, locals, rejected, shadowed);
