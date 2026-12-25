/* global foo, Object */
/* global foo:writable */
/*globals bar */
var a: number;
var a: string;
var b = 1, b = 2;
function f1() {}
function f1() {}
function f2(): void;
function f2(x?: number) { return x; }
function f3(p: number) { var p = 1; return p; }
const f4 = (q: number) => { var q: number; return q; };
const f5 = function (r: string) { var r: string; return r; };
interface I1 { a: string }
interface I1 { b: string }
class C1 {}
interface C1 { c: number }
namespace C1 { export const d = 1; }
class C2 {}
class C2 {}
interface C2 {}
function F3() {}
namespace F3 { export const e = 1; }
enum E1 { A }
namespace E1 { export const f = 1; }
enum E2 { B }
enum E2 { C = 2 }
namespace N1 { export const g = 1; }
namespace N1 { export const h = 1; }
namespace N2.N3 { export const i = 1; }
namespace N2.N3 { export const j = 1; }
type T1 = string;
interface T1 {}
{
  var k;
  let l: number;
  { var k; }
  void l;
}
for (let m = 0, m2 = 1; m < 1; m++) { var m2: number; }
for (var n of [1]) { var n: number; }
switch (a) {
  case 1:
    let o = 1;
    void o;
}
try {} catch (e) { var e2; var e2; }
class C3 {
  static { var s; var s; }
  m(t: number) { var t; return t; }
  constructor(private u: number) { var u; void u; }
}
namespace N4 { var v; var v; }
declare global { var w: number; var w: number; }
import { x } from './x';
import { x as y } from './x';
var y;
export { a, b, f1, f2, f3, f4, f5, C1, C2, F3, E1, E2, N1, N2, type T1, C3, N4, x, y, k };

// What typescript-eslint's rule leaves out: overloads, and declarations that merge.
declare function overloaded(a: string): void;
declare function overloaded(a: number): void;
declare const declared: string;
declare const declared: string;
type Twice = 1;
type Twice = 2;
class WithStatic { static { var s; let t; { let t; var s; } function u() {} function u() {} } static { var s; } }
class Generic<T, T> { method<U, U>(a: U, a2: T) { type U = 1; type V = 1; interface V {} } }
function parameters(a, [a], { a }, ...a) { var arguments; }
const arrows = (a, b) => { var a, b; let c; };
const named = function named() { var named; };
function withThis(this: Window) { var self; var self; }
type Fn = (a: string, a: number) => void;
interface Signature { (a: string, a: string): void }
enum Members { A, A, B = 1 }
namespace Space { export var inside; export var inside; function f() {} function f() {} }
declare module 'other' { var inOther; var inOther; }
for (var i in {}) { var i; }
for (const i of []) { var j; var j; const k = 1; }
for (let i = 0; ;) { let i; var l; var l; }
switch (1) { case 1: function inCase() {} default: function inCase() {} }
{ function inBlock() {} function inBlock() {} class InBlock {} interface InBlock {} }
if (1) { var inIf; } else { var inIf; }
try { var error; } catch (error) { var error; } finally { var error; }
label: { var labelled; var labelled; }
import type { Imported } from './x';
import { type Imported } from './x';
import Imported = Space.inside;
import * as Imported from './x';
var ñandú, ñandú: string, /* c */ ñandú = 1;
var { a: destructured, ...destructured } = {} as any, [destructured] = [] as any;
type Infer<X> = X extends [infer P, infer P] ? P : never;
type Mapped = { [K in string]: { [K in string]: K } };
var withDefinite!: string; var withDefinite!: string;
