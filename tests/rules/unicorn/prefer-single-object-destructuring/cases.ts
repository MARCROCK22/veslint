interface Foo {
  bar: number;
  baz: string;
  1: string;
  'x-y': string;
}
declare function getFoo(value?: unknown): Foo;
declare const declared: Foo;
const shared = getFoo();
export const readShared = () => shared;

function merged() {
  const { bar } = shared;
  const { baz } = shared;
  return [bar, baz];
}

function mergedThree() {
  let { bar } = shared;
  let { baz: renamed, } = shared;
  let { 'x-y': xy, 1: one } = shared;
  bar++;
  return [bar, renamed, xy, one];
}

function notMerged(parameter: Foo) {
  const { bar } = shared;
  let { baz } = shared;
  const { bar: again } = parameter;
  const { baz: other } = parameter;
  const { bar: third } = declared;
  const { baz: fourth } = declared;
  var { bar: fifth } = shared;
  var { baz: sixth } = shared;
  baz += '';
  return [bar, baz, again, other, third, fourth, fifth, sixth];
}

function duplicated() {
  const { bar } = shared;
  const { bar: second } = shared;
  const { 1: one } = shared;
  const { '1': other } = shared;
  const { 0x1: third } = shared;
  return [bar, second, one, other, third];
}

function complex() {
  const { bar = 1 } = shared;
  const { baz } = shared;
  const { ...rest } = shared;
  const { ['bar']: key } = shared;
  const {} = shared;
  const { bar: typed }: Foo = shared;
  const { baz: last } = shared;
  return [bar, baz, rest, key, typed, last];
}

function comments() {
  const { bar } = shared; // trailing ñ 😀
  const { baz } = shared;
  const { /* keep */ 1: one } = shared;
  return [bar, baz, one];
}

function inlined() {
  const ñandú = getFoo('😀');
  const { bar } = ñandú;
  const foo = (getFoo() as Foo)!;
  let { baz } = foo;
  baz += '';
  const wrapped = (getFoo()) satisfies Foo;
  const { 1: one } = (wrapped);
  return [bar, baz, one];
}

function inlinedInitializers() {
  const a = [getFoo()][0]!;
  const { bar: first } = a;
  const b = new (class { bar = 1 })();
  const { bar: second } = b;
  const c = getFoo?.();
  const { bar: third } = c;
  const d = shared;
  const { bar: fourth } = d;
  const e = { bar: 1 };
  const { bar: fifth } = e;
  const f = (() => 1) as unknown as Foo;
  const { bar: sixth } = f;
  const g = String.raw`x`;
  const { length } = g;
  return [first, second, third, fourth, fifth, sixth, length];
}

async function awaited() {
  const foo = await Promise.resolve(getFoo());
  const { bar } = foo;
  return bar;
}

function notInlined() {
  const a: Foo = getFoo();
  const { bar: first } = a;
  const b = getFoo();
  const { bar: second } = b;
  const c = getFoo(), other = 1;
  const { bar: third } = c;
  let d = getFoo();
  const { bar: fourth } = d;
  d = getFoo();
  const e = getFoo();
  const { bar: fifth } = e;
  type E = typeof e;
  const f = getFoo();
  const { bar: sixth }: Foo = f;
  return [first, second, third, fourth, fifth, sixth, b, other, null as unknown as E];
}

function evaluated() {
  const foo = getFoo();
  const { bar } = foo;
  return [eval('foo.bar'), bar];
}

function inlinedThenMerged() {
  const foo = getFoo();
  const { bar } = foo;
  const { baz } = foo;
  return [bar, baz];
}

function cases(value: number) {
  switch (value) {
    case 1:
      const foo = getFoo();
      const { bar } = foo;
      return bar;
    default: {
      const { bar } = shared;
      const { baz } = shared;
      return [bar, baz];
    }
  }
}

class Box {
  static {
    const foo = getFoo();
    const { bar } = foo;
    console.log(bar);
  }
}

for (const item of [getFoo()]) {
  const { bar } = item;
  const { baz } = item;
  console.log(bar, baz);
}

namespace Space {
  const { bar } = shared;
  const { baz } = shared;
  console.log(bar, baz);
}

const { bar: top } = shared;
const { baz: topAgain } = shared;
export const { bar: exported } = shared;
export { Box, Space, awaited, cases, comments, complex, duplicated, evaluated, inlined, inlinedInitializers, inlinedThenMerged, merged, mergedThree, notInlined, notMerged, top, topAgain };
