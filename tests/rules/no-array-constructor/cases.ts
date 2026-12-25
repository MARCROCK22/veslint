declare const args: number[];
declare const x: any;
const a = new Array();
const b = Array();
const c = new Array;
const d = new Array(1);
const e = Array(1, 2);
const f = new Array(...args);
const g = Array(1, ...args);
const h = Array(...args, ...args);
const i = Array(1, 2, ...args);
const j = new Array<number>();
const k = Array<number>(1, 2);
const l = Array?.();
const m = Array?.(1, 2);
const n = new Array(/* inside */);
const o = new /* before */ Array(1, 2);
const p = Array /* between */ (1, 2);
const q = Array(1, /* args */ 2);
const r = new Array(1, 2,);
const s = (Array)(1, 2);
const t = new (Array)(1, 2);
const u = (new (Array)(1, 2)).length;
const v = Array(1, 2)[0];
const w = Array('ñ', '😀'), after = Array('😀', 2);
const y = new Array('a' as string, 'b'!);
const z = (Array as any)(1, 2);
const aa = Array!(1, 2);
const bb = window.Array(1, 2);
const cc = new Array(new Array(1, 2), Array());
const dd = \u0041rray(1, 2);
foo
Array(1, 2)
foo;
Array(1, 2);
let ee = 1
Array()
if (x) Array(1, 2)
else Array(3, 4)
function fn() { Array(1, 2) }
class Klass { field = Array(1, 2)
  other
  ['x'] = Array() }
const ff = { a: Array(1, 2) }
Array(1, 2).forEach(String)
type T = string
Array(1, 2)
interface I {}
Array(1, 2)
enum E { A }
Array(1, 2)
import eq = E.A
Array(1, 2)
let typed: number
Array(1, 2)
let asserted = x as number
Array(1, 2)
let satisfied = x satisfies number
Array(...args)
let nonNull = x!
Array(1, 2)
declare function declared(): void
Array(1, 2)
x++
Array(1, 2)
const func = function () {}
Array(1, 2)
const obj = {}
Array(1, 2)
const arrow = () => {}
Array(1, 2)
do {} while (x)
Array(1, 2)
const template = `a`
Array(1)
const regex = /a/
Array()
const multi = new Array(
  1,
  2,
);
declare var foo: any;
async function as() { await Array(1, 2); return Array(1, 2) }
function* gen() { yield Array(1, 2); yield
  Array(1, 2) }
label: Array(1, 2)
