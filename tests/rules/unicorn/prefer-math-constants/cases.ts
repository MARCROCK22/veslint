const a = 3.14;
const b = 3.1415;
const c = 3.14159;
const d = 3.1416;
const e = 3.141592653589793;
const f = 3.1415926535897932;
const g = 3.15;
const h = 2.718;
const i = 2.72;
const j = 2.71828182845905;
const k = 2.71828182845904;
const l = 0.6931;
const m = .6931;
const n = 0.69;
const o = 2.3026;
const p = 1.4427;
const q = 0.4343;
const r = 1.4142;
const s = 1.41;
const t = 0.7071;
const u = .7071067811865476;
const v = 0.707106781186548;
const w = 3.1_4159;
const x = 3.14e0;
const y = -3.14;
const z = +3.14;
const ab = 2 * 3.14 * 5;
const ac = typeof 3.14;
const ad = 'ñ 😀' + 3.14;
const ae = { 3.14: 1, [3.14]: 2, a: 3.14 };
const af = (3.14).toFixed();
const ag = 3.14 as const;
const ah = [3.14, -3.14] as const;
const ai = { a: 3.14 } satisfies { a: 3.14 };
const aj = 3.14 as number;
const ak = <3.14>3.14;
const al = [...[3.14]] as const;
const am = (() => 3.14) satisfies () => number;
type T = 3.14 | -3.14;
interface I {
  3.14: number;
  [3.14]: number;
}
class K {
  3.14 = 3.14;
  static [3.14]() {}
}
enum E {
  a = 3.14,
  b = -3.14,
}
function returned() {
  return 3.14;
}
function keyword() {
  if (a) return.7071;
  switch (a) {
    case.7071:
      return 1;
  }
  return 1;
}
const quoted = '3.14';
const sqrt = 1.41421356237;
const sqrt2 = 1.41421356238;
const long = 3.14159265358979300;
