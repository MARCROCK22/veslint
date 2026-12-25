declare const a: any;
declare const b: any;

// Reported with "always": a fix when both sides have one type, a suggestion otherwise.
if (a == b) {}
if (a != b) {}
if (typeof a == 'string') {}
if ('x' != 'y') {}
if (1 == 2) {}
if (a == null) {}
if (true == false) {}
if (/re/ == null) {}
if ((a) /* c */ == (b)) {}

// Not reported.
if (a === b) {}
if (a !== null) {}

// Templates without expressions are strings: a fix (10.15.0).
if (`a` == `b`) {}
if (`a` != 'b') {}

// A typeof expression alone has no fix; `== null` has a suggestion with undefined (10.17.0).
if (typeof a == b) {}
if (b != typeof a) {}
if (typeof a == typeof b) {}
if (`${a}` == 'x') {}
declare const o: any;
declare function call(): any;
const c1 = o.p != null;
const c2 = null == o['p'][a];
const c3 = o?.p[0] == null;
const c4 = o!.p == null;
const c5 = call() == null;
const c6 = o[call()] == null;
const c7 = (o).p /* c */ == /* d */ (null);
const c8 = a == null && b;
const c9 = a == null || b;
const c10 = (a == null) && b;
const c11 = !(a != null || b);
const c12 = a == null == b;
a == null && call()
a != null || call();
class P extends Array {
  #q = 1;
  m() {
    return [this == null, super.length != null, this.#q == null, new.target == null];
  }
}
const c13 = import.meta != null;
const c14 = (a as string) == null;
function local(undefined: any) {
  return a == null;
}
const c15 = [
  a
  ==
  null,
];
