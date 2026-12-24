declare function use(f: unknown): void;

// Reported with "always".
use(function () {});
use(async function () {});
use(function* () {});
const a = function () {};
const o = { b: function () {}, ['c']: function () {}, [Symbol.iterator]: function () {} };
class K {
  p = function () {};
  static q = async function () {};
  #r = function () {};
}
export default function () {}

// Not reported.
use(function named() {});
use(() => {});
const m = { n() {}, get g() { return 1; }, set s(_: number) {} };
class L {
  m() {}
}
function decl() {}

// Decorated members, auto-accessors and overloads.
declare function wrap(...a: unknown[]): any;
class Decorated {
  @wrap p = function () {};
  @wrap
  q = function () {};
  @wrap m() {}
  accessor t = function () {};
}

// The head of a function ends at the parameters, after its type parameters; an auto-accessor is
// a field (10.17.0).
use(function <T extends () => void>() {});
use({ a: function <T extends (x: number) => void>(b: T) {} });
class Accessors {
  static accessor a = function () {};
  accessor #b = async function* <T extends () => void>() {};
  accessor 'c' = function named() {};
  accessor ['d'] = function () {};
}
