declare const cond: boolean;
declare function dec(...args: unknown[]): any;
declare function never(): never;
function a() { if (cond) { return 1; } else { return; } }
function b() { if (cond) return; return 2; }
function c() { if (cond) return 1; }
function d(): number | undefined { if (cond) { return 1; } }
function e() { if (cond) { return 1; } throw new Error(); }
function f() { while (true) { if (cond) return 1; } }
function g() { for (;;) { if (cond) return 1; else break; } }
function h() { try { return 1; } catch { } }
function i() { try { return 1; } finally { never(); } }
function j() { switch (1 as number) { case 1: return 1; default: return 2; } }
function k() { switch (1 as number) { case 1: return 1; } }
const arrow = () => { if (cond) return 1; };
const arrowTyped = (x: () => void): number | void => { if (cond) return 1; };
const arrowComment = () /* a */ => /* => */ { if (cond) { return 1; } };
const asyncArrow = async () => { if (cond) return 1; return; };
const expression = function () { if (cond) return 1; };
const namedExpression = function named() { if (cond) return 1; };
const Upper = function Upper() { if (cond) return 1; };
function Constructor() { if (cond) return 1; return; }
function Upper2() { if (cond) return 1; }
function Ñu() { if (cond) return 1; }
function _under() { if (cond) return 1; }
function* gen() { if (cond) return 1; yield 2; }
async function asyncFunction() { if (cond) return 1; }
async function* asyncGen() { if (cond) return 1; return; }
function generic<T>(x: T): T | undefined { if (cond) return x; }
function overload(a: string): number;
function overload(a: unknown): number | undefined { if (cond) return 1; }
function isString(x: unknown): x is string { if (cond) return true; return; }
class Klass {
  constructor() { if (cond) return {} as Klass; }
  method() { if (cond) return 1; }
  async asyncMethod() { if (cond) return 1; return; }
  get getter() { if (cond) return 1; }
  set setter(value: number) { if (value) return; return undefined; }
  static staticMethod() { if (cond) return 1; }
  #privateMethod() { if (cond) return 1; }
  ['computed']() { if (cond) return 1; }
  [String(1)]() { if (cond) return 1; }
  'quoted'() { if (cond) return 1; }
  @dec decorated() { if (cond) return 1; }
  field = () => { if (cond) return 1; };
  functionField = function () { if (cond) return 1; };
  accessor acc = function () { if (cond) return 1; return; };
  static { const inner = () => { if (cond) return 1; }; inner(); }
}
const object = {
  method() { if (cond) return 1; },
  async asyncMethod() { if (cond) return 1; },
  *generatorMethod() { if (cond) return 1; },
  get getter() { if (cond) return 1; },
  property: function () { if (cond) return 1; },
  arrow: () => { if (cond) return 1; },
  'quoted name': function name() { if (cond) return 1; return; },
  [`t`]() { if (cond) return 1; },
};
function undefinedValue() { if (cond) return undefined; return 1; }
function undefinedValue2() { if (cond) return undefined; return; }
function voidValue() { if (cond) return void 0; return; }
function voidValue2() { if (cond) return void 0; return 1; }
function casted() { if (cond) return (undefined as undefined); return; }
function nested() { return function () { if (cond) return 1; return; }; }
function label() { outer: for (const x of [1]) { if (x) { break outer; } return 1; } }
function logical() { return cond && never(); }
function afterReturn() { return 1; return; }
function emoji() { if ('😀') { return '😀'; } return; }
export default function () { if (cond) return 1; }
namespace Space { export function inner() { if (cond) return 1; } }
declare function declared(): number;
