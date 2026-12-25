var a;
let b, c = 1, d: number;
const e = 1;
let { f } = { f: 1 };
let [g] = [1];
let h!: number;
let i: string = 'x', j;
declare let k: number;
declare const l: number, m: string;
declare var n;
for (let o = 0, p; o < 1; o++) { let q; }
for (let r of [1]) { var s = r; }
for (const t in {}) { let u = t; }
for (var v; ;) { break; }
for (let w = 0; w < 1; w++) let_: { let x1; }
function fn() { let y; var z = 2; let ñ: string; let aa = '😀', bb; }
namespace Space { let inner; export let outer: number; export const constant = 1; }
declare namespace Ambient { let inner: number; const c1: number; namespace Nested { let deep; } let after; }
declare namespace Dotted.Name { let inner; }
namespace Holder { export declare namespace Deep { let inner; } let after; let afterInit = 1; }
declare module 'external' { let inner: string; export let outer: number; }
declare global { var globalVariable: number; let other; }
namespace Outside { let after; }
module Old { let inner; }
export let exported;
export let exportedInit = 1;
export declare let exportedDeclared: string;
if (a) { let blockScoped; }
switch (1 as number) { case 1: let inCase; }
class Klass { field; static { let inStatic; } }
using resource = null;
using noResource = (null as any), secondResource = null;
let /* a */ commented /* b */ : number /* c */;
let multiline:
  | string
  | number;
var fnValue = function () { let deep; };
let undef = undefined;
async function asyncOne() { await using res = null; for await (const x2 of []) { let x3; } for (using y2 of []) {} }
