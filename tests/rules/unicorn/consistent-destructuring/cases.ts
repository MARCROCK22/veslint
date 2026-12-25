interface Foo {
  a: number;
  b?: string;
  c: { d: number };
  method: () => void;
}
declare const foo: Foo;
declare const other: Foo;
declare function use(...values: unknown[]): void;
declare const flag: boolean;

function reported() {
  const { a, b: renamed, c } = foo;
  use(a, renamed, c);
  if (flag) {
    const inner = foo.a + 1; // ñ 😀
    use(inner);
  }
  const text = `ñ 😀 ${foo.b}`;
  return [text, foo.c.d, (foo).a, foo!.a, (foo as Foo).a, (<Foo>foo).b, foo?.a, foo /* keep */ .a, foo.a as number, foo.a!];
}

function calls() {
  const { a, method } = foo;
  use(foo.a);
  use(1);
  use(foo.a, a, method);
}

function argument() {
  const { a } = foo;
  return use(a, foo.a);
}

function receiver() {
  const { method } = foo;
  foo.method();
  foo.method!();
  (foo.method as () => void)();
  new (foo.method as unknown as new () => Foo)();
  return [method, foo.method, foo['method']];
}

function nested() {
  const { a } = foo;
  const read = () => foo.a + a;
  function inner(foo: Foo) {
    return foo.a;
  }
  return [read, inner];
}

function writes(value: Foo) {
  const { a, c } = value;
  value.c = other.c;
  const first = [value.a, value.c, a, c];
  [value.a] = [1];
  return [first, value.a];
}

function writesLater(value: Foo) {
  const { a } = value;
  const first = value.a;
  value.a = 2;
  return [first, a];
}

function patterns(value: Foo) {
  const { a, b, c } = value;
  ({ a: value.a, ...value.c } = other as never);
  for (value.b of ['x']) {
    use();
  }
  return [value.a, value.b, value.c, a, b, c];
}

function deleted(value: Foo) {
  const { b, a } = value;
  delete value.b;
  value.a++;
  return [value.b, value.a, a, b];
}

function reassigned(value: Foo) {
  const { a } = value;
  const before = value.a;
  value = other;
  return [before, value.a, a];
}

function reassignedInside(value: Foo) {
  const { a } = value;
  const change = () => {
    value = other;
  };
  return [value.a, a, change];
}

function loops(value: Foo) {
  const { a } = value;
  for (let i = 0; i < 2; i++) {
    const read = value.a;
    value.a = read + 1;
  }
  while (flag) {
    const { b } = value;
    const read = value.b;
    value.b = read;
    return [a, b];
  }
  return a;
}

function guards(value: Foo) {
  const { b, a } = value;
  if ('b' in value) {
    return [value.b, value.a];
  }
  const second = 'b' in value && value.b;
  const third = 'b' in value ? value.b : value.a;
  const fourth = flag && 'b' in value && (() => value.b);
  function late() {
    return value.b;
  }
  if (`b` in value) return value.b;
  else return [value.b, a, b, second, third, fourth, late];
}

class Box {
  size = 1;
  name = 'x';
  static total = 2;
  read() {
    const { size, name } = this;
    const arrow = () => this.size;
    const regular = function (this: Box) {
      return this.size;
    };
    this.name = 'y';
    return [this.size, this.name, size, name, arrow, regular];
  }
  static {
    const { total } = this;
    use(total);
  }
  static other = () => {
    const { total } = this;
    return this.total + total;
  };
}

function shadowed() {
  const { a } = foo;
  {
    const a = 2;
    use(a);
    return foo.a;
  }
}

function several() {
  const { a } = foo;
  const { a: second } = foo;
  const { 'a': third, ['b']: fourth, c: { d } } = foo;
  return [a, second, third, fourth, d, foo.a, foo.b, foo.c];
}

function lets() {
  let { a } = foo;
  var { b } = foo;
  a++;
  return [a, b, foo.a, foo.b];
}

function tagged() {
  const { method } = foo;
  return (foo.method as never as (s: TemplateStringsArray) => string)`x` + String(method);
}

function newBetween() {
  const { a } = foo;
  const made = new Map();
  return [foo.a, a, made];
}

function tagBetween() {
  const { a } = foo;
  const made = String.raw`x`;
  return [foo.a, a, made];
}

const { c: { d: deep }, ...rest } = foo;
use(foo.c, rest, deep);
export { Box, argument, calls, deleted, guards, lets, loops, nested, newBetween, patterns, reassigned, reassignedInside, receiver, reported, several, shadowed, tagBetween, tagged, writes, writesLater };
