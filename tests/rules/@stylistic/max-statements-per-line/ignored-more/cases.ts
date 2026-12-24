declare const a: any, b: any
const c = 1; const d = 2
const e = 1; const f = 2; const g = 3
function h() { a() }
function i() { a(); b() }
function j() { a(); b() } const k = 1
const l = () => { a(); b() }
const m = function () { a() }; const n = 1
if (a) b()
if (a) b(); else a()
if (a) { b() }
if (a) { b() } else { a() }
if (a) { b(); a() } else if (b) { a() }
for (;;) a()
for (const x of a) { b(x) }
for (const x in a) b(x)
while (a) b()
do b(); while (a)
do { b() } while (a); a()
switch (a) { case 1: b(); break; default: a() }
switch (a) { case 1: }
try { a() } catch { b() } finally { a() }
label: for (;;) { break label }
label2: a()
;;;
; a(); ; b()
debugger; a()
throw a; a()
class K { x = 1; y = 2; z = 3 }
class K2 { static { a(); b() } m() { a(); b() } } a()
export const o = 1; export const p = 2
export function q() { a() } export default function () { a() }
export { c }; export * from 'x'; import 'y'
import z from 'z'; import { w } from 'w'
type T1 = 1; type T2 = 2; type T3 = 3
interface I1 {} interface I2 {}
enum E1 {} enum E2 {}
declare function r(): void; declare function r(x: 1): void
namespace N { const x = 1; const y = 2 }
declare const s: any; declare const t: any
{ a(); b() }
{ a() } { b() }
const u = { m() { a(); b() }, n: () => { a() } }; a()
function v() { return () => { return 1 } }
a(); /* c */ b() // d
const ñ = '𝒳'; const é = 1; a(ñ)
a(function () { a(); b() }, () => { a(); b() }); b()
if (a) {
  b(); a() } b()
export = a; import aa = require('aa')
async function ab() { await a; for await (const x of a) b(x) }
