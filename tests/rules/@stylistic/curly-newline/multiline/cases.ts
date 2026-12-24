declare const a: any, b: any, c: any, list: any[]
function empty() {}
function spaced() { }
function one() { a() }
function two() { a(); b() }
function three() { a(); b(); c() }
function broken() {
  a()
}
function onlyOpen() {
  a() }
function onlyClose() { a()
}
function multi() { a()
  b() }
function comment() { /* only */ }
function lineComment() { // first
  a()
}
function commented() { /* x */ a() /* y */ }
function commentBetween() { a() // last
}
function overload(x: string): void
function overload(x: any) { a(x) }
const fe = function () { a() }
const fe2 = function named(this: Window) { a()
}
const arrow = () => { a() }
const arrow2 = async <T,>(x: T) => {
  await a(x) }
const notBlock = () => ({ a })
const objectWith = { method() { a() }, get x() { return 1 }, set x(v) { a(v)
}, async *gen() { yield 1 } }
if (a) { b() } else { c() }
if (a) {
  b() } else { c()
}
if (a) { b() } else if (b) { c() } else {
  a()
}
if (a) b(); else { c() }
do { a() } while (b)
do {
  a() } while (b)
for (const k in a) { b(k) }
for (const v of list) { b(v)
}
for (let i = 0; i < 3; i++) { a(i) }
for (;;) {
  a() }
while (a) { b(); c() }
switch (a) { case 1: b(); break }
switch (a) {
  case 1: { b() }
  case 2: { b(); c()
  }
  default: { a() } }
switch (a) {}
switch (a) { }
switch (a) { // comment
  case 1:
}
switch ((a)) { case 1: }
try { a() } catch { b() } finally { c() }
try {
  a() } catch (e) { b(e)
} finally {
  c()
}
{ a() }
{
  a() }
{ { a() } }
class Empty {}
class K { x = 1 }
class K2 { x = 1; y = 2
}
class K3 { static { a() } method() { b() } constructor(private z: number) { a(z) }
  declare w: string }
class K4 extends (class { q = 1 }) implements Iface {
  get v() { return 1 } }
const ce = class { x = 1 }
interface Iface { x?: number }
type Obj = { a: 1 }
enum E { A, B }
namespace N { export const x = 1 }
namespace N2 {
  export const x = 1; export const y = 2 }
namespace N3 {}
declare module 'm' { export const z: number }
abstract class Abs { abstract m(): void
  private p?: string }
label: { a(); break label }
const ünï = () => { a('𝒳é') }
