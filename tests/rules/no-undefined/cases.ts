declare const o: any;
// Reported: the references.
undefined;
undefined.x;
undefined();
let a = undefined;
o.undefined = undefined;
o[undefined];
const object = { undefined, a: undefined, [undefined]: 1 };
undefined as any;
undefined!;
(undefined);
undefined === o;
typeof undefined;
void undefined;
`${undefined}`;
[undefined, undefined];
undefined = 1;
undefined++;
[undefined] = [1];
({ undefined } = o);
({ undefined = 1 } = o);
({ a: undefined } = o);
export { undefined as other };
type Query = typeof undefined;
let qualified: undefined.x;
class Extends extends undefined {}
enum Values {
  A = undefined,
}
\u0075ndefined;
// Reported: the declarations, with their references.
function parameter(undefined: any) {
  return undefined;
}
function defaults(undefined: number = 1, b = undefined) {}
function optional(undefined?: string, ...rest: any[]) {}
function rest(...undefined: any[]) {}
function pattern({ undefined }: any, [c = undefined]: any) {}
function patterns({ undefined = 1 }: any) {}
function renamed({ a: undefined }: any) {}
function variable() {
  var undefined: number = 1, d;
  var undefined: number;
  undefined;
}
function lexical() {
  let undefined!: any;
  const inner = () => undefined;
}
(function undefined() {
  undefined();
});
(class undefined {
  method() {
    return undefined;
  }
});
try {
} catch (undefined) {
  undefined;
}
for (const undefined of [1]) {
}
enum Members {
  undefined = 1,
  B = undefined,
}
enum Quoted {
  'undefined' = 1,
  B = undefined,
}
class C {
  constructor(private undefined: any, @o() readonly x = undefined) {}
}
type Generic<undefined> = [undefined];
type Infer<T> = T extends infer undefined ? undefined : never;
namespace N {
  export const undefined = 1;
  undefined;
}
declare function ambient(undefined: any): undefined is any;
// Not reported: the type, a property or a string.
let type: undefined;
let union: string | undefined;
o.undefined;
o?.undefined;
const key = { undefined: 1, 'undefined ': 1 };
class Property {
  undefined = 1;
}
type Member = { undefined: 1 };
import type { undefined as imported } from './a';
undefined: for (;;) {
  break undefined;
}
/* eslint-disable-next-line no-undefined */
undefined;
export { a, object, Query, qualified, Extends, Values, parameter, defaults, optional, rest, pattern, patterns, renamed, variable, lexical, Members, Quoted, C, Generic, Infer, N, ambient, type, union, key, Property, Member, imported };
