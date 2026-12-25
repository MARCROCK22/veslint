// Reported: a parameter is written.
function plain(a: number, b?: string, ...rest: number[]) {
  a = 1;
  b += 'x';
  rest = [];
  a++;
  [a] = [1];
  ({ a, b: b } = {} as any);
  ({ a = 1, b: [b = 'x'] } = {} as any);
  for (a of [1]) {}
  for (a in {}) {}
  (a as any) = 2;
  a! = 3;
  (<any>a) = 4;
  (a satisfies number)++;
}
const arrow = (a: any) => (a = 1);
const expression = function named(a: any) {
  (() => {
    a &&= 1;
  })();
};
const patterns = ({ a, b: { c } = {} as any, ...rest }: any, [d, , e = 1]: any[] = []) => {
  a = c = rest = d = e = 1;
};
class C {
  constructor(private a: string, readonly b = 1) {
    a = 'x';
    b = 2;
  }
  method<T>(this: C, a: T, @dec b: T) {
    a = b;
    b = a;
  }
  set value(value: number) {
    value = 1;
  }
  static async *generator(a: any) {
    a = yield a;
  }
  #private(a: any) {
    a ||= 1;
  }
}
const object = {
  method(a: any) {
    a = 1;
  },
  set value(a: any) {
    a--;
  },
};
function redeclared(a: any) {
  var a: any = 1;
  a = 2;
  function a() {}
}
// Not reported: the initial value, its properties (without the option), or another variable.
function clean(a = 1, { b = 2 }: any = {}) {
  a.toFixed();
  b.c = 1;
  let c = a;
  c = 2;
  {
    let a = 1;
    a = 2;
  }
  function inner(a: any) {
    return a;
  }
  return (c: any) => c;
}
declare function dec(...args: any[]): void;
declare function overload(a: any): any;
function overloaded(a: string): void;
function overloaded(a: any): void {
  a = 1;
}
abstract class D {
  abstract method(a: any): any;
}
try {
} catch (error) {
  error = 1;
}
enum E {
  A = ((a: any) => (a = 1))(1),
}
namespace N {
  export function inside(a: any) {
    a = 1;
  }
}
type F = (a: any) => typeof a;
/* eslint-disable no-param-reassign */
function disabled(a: any) {
  a = 1;
}
export { plain, arrow, expression, patterns, C, object, redeclared, clean, overload, overloaded, D, E, N, F, disabled };
