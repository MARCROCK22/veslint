declare const a: any, b: any, c: any, d: any;
function plain() {}
function branches(list: number[]) {
  if (a) b();
  else if (b) c();
  else d();
}
function loops(list: number[]) {
  for (const x of list) x;
  for (const x in list) x;
  for (;;) break;
  while (a) b();
  do b(); while (a);
}
async function waits() {
  for await (const x of a) x;
}
function logical() {
  return a && b || c;
}
function assigned() {
  a ||= b;
  a &&= b;
  a ??= b;
  a += b;
  a |= b;
}
function ternary() {
  return a ? b : c;
}
function caught() {
  try {
    a();
  } catch {
    b();
  } finally {
    c();
  }
}
function chosen(x: number) {
  switch (x) {
    case 1:
    case 2:
      return a;
    default:
      return b;
  }
}
function onlyDefault(x: number) {
  switch (x) {
    default:
  }
}
function none(x: number) {
  switch (x) {
  }
}
function defaults(x = 1, { y = 2, z: { w = 3 } = {} as any } = {} as any, [v = 4] = []) {}
class Properties {
  constructor(private x = 1, public y = a ?? 2) {}
}
function optional(x?: { y?: { z(): number } }) {
  return x?.y?.z?.();
}
function asserted(x?: { y?: any }) {
  return (x?.y as any)?.z!?.();
}
function notOptional(x: { y: () => void }) {
  x.y();
}
function enumerated() {
  enum Inside {
    A = 1 && 2,
    B = 3 || 4,
  }
}
function types<T>(): T extends string ? 1 : 2 {
  type Local<U> = U extends string ? 1 : 2;
  return a;
}
function nested() {
  const inner = () => a || b;
  return function () {
    return a && b;
  };
}
class Fields {
  x = a || b;
  static y = a && b;
  accessor z = a || b;
  z1 = () => a || b;
  z2 = (function () { return a || b; })();
  [a || 'key'] = 1;
  static { a || b; }
  static {
    a ? b : c;
  }
  @(a || b) decorated() {}
  @(a && b) field: number = a ?? b;
  method(p = a || b) {}
  nested = class {
    inner = a || b;
  };
}
function aroundClass() {
  a || b;
  class Local {
    x = a || b;
    [a ? 'x1' : 'x2'] = a || b;
    accessor y = a || b;
    static { a || b; }
    method() { a || b; }
  }
}
abstract class Bodiless {
  abstract method(x?: number): void;
  overload(x: string): void;
  overload(x: unknown = a || b) {}
}
namespace Space {
  export const value = a || b;
  export function inside() { return a || b; }
}
const template = () => `${a || b}`;
const tagged = () => a`${a ? b : c}`;
outer: for (const x of a) { if (x) continue outer; }
function withLabel() { label: while (a) { break label; } }
export default (x: number) => (x ? a : b);
