declare const key: string;
declare const object: any;
declare const array: any[];
const constant = 'ñ 😀';
let changing = 'x';
const table = { name: 'x' } as const;
const made = String(1);
enum Names { First = 'first' }

export function keys() {
  const { [key]: a } = object;
  const { [key]: b, ...restB } = object;
  const { [constant]: c, ...restC } = object;
  const { [changing]: d, ...restD } = object;
  const { [table.name]: e, ...restE } = object;
  const { [made]: f, ...restF } = object;
  const { [Math.PI]: g, ...restG } = object;
  const { [Math.random()]: h, ...restH } = object;
  const { [String.raw`x${1}`]: i, ...restI } = object;
  const { [Names.First]: j, ...restJ } = object;
  const { ['x' as string]: k, ...restK } = object;
  const { [('x')]: l, ...restL } = object;
  const { [1 + 1]: m, ...restM } = object;
  const { [`x${key}`]: n, ...restN } = object;
  const { [undefined!]: o, ...restO } = object;
  const { [Symbol.iterator]: p, ...restP } = object;
  const { [key!]: q = 1, r, ...restQ } = object;
  const { [['a'][0]!]: s, ...restS } = object;
  const { [Number.MAX_SAFE_INTEGER]: t, ...restT } = object;
  changing = 'y';
  return [a, b, restB, c, restC, d, restD, e, restE, f, restF, g, restG, h, restH, i, restI, j, restJ, k, restK, l, restL, m, restM, n, restN, o, restO, p, restP, q, r, restQ, s, restS, t, restT];
}

export function nested({ a: [first] }: any, { b: { c: { d } } }: any, [{ e: [f] = [] }]: any = [{}]) {
  const { g: { h: { i: { j } } } } = object;
  const { k: [{ l: { m } }], ...rest } = object;
  const [[n], { o }] = array;
  const { p: { q = ({ r: { s: { t } } }: any) => t } } = object;
  return [first, d, f, j, m, rest, n, o, q];
}

export class Box {
  bar: any;
  static shared: any;
  constructor({ x: { y: [z] } }: any = {}) {
    console.log(z);
    ({ a: this.bar } = object);
    ({ a: this.bar!, b: (this.bar as any), c: <any>this.bar } = object);
    ({ a: Box.shared.deep = 1, ...this.bar } = object);
    ({ a: [this.bar], b: { c: this.bar } } = object);
    [this.bar, { d: object[key] }] = array;
    ({ [key]: this.bar } = object);
  }
}

for (const { a: [b] } of array) console.log(b);
for ({ a: object.b } of array) console.log();
for ({ a: { b: { c: object.d } } } of array) console.log();
try {
  console.log();
} catch ({ message: [character] }: any) {
  console.log(character);
}
export const literal = { [key]: [1], a: { b: { c: { d: object.e } } } };
