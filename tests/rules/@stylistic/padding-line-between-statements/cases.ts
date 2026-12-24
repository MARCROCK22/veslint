"use strict"
'another directive'
import x from 'x'
import 'y'
const r1 = require('a')
const r2 = require('b').c, r3 = 1
const r4 = foo.require('c')
let l1 = 1
let l2 = {
  a: 1,
}
var v1 = 1
var v2 = [
  1,
]

const c1 = 1
const c2 = {
  b: 1,
}
declare const foo: any, module: any, exports: any
module.exports = 1
exports.a = 2
module.exports.b = 3
foo()
foo({
  a: 1,
})
;(function () {})()
!function () {}()
;(() => {})()
;(async () => {
  foo()
})()
function f1() {}
function f2() {
  const a = 1
  foo()
  return a
}
function f3(x: 1): void
function f3(x: 2): void
function f3(x: any) {
  // comment
  return x
}
if (foo) foo()
if (foo) {
  foo()
} else {
  foo()
}
for (;;) { break }
for (const a of foo) {
  if (a) continue
  foo()
  continue
}
for (const a in foo) {}
while (foo) {
  foo()
}
do {
  foo()
} while (foo)
do foo(); while (foo)
switch (foo) {
  case 1:
    foo()
    break
  case 2:

  case 3: {
    foo()
  }
  default:
    foo()
}
try {
  throw foo
} catch {
  debugger
}
class K1 {}
class K2 {
  static {
    foo()
    const a = 1
  }

  x = 1
  m() {}
}
abstract class K3 {}
interface I1 { a: 1 }
interface I2 {
  m(): void
  n(x: 1): void

  n(x: 2): void
  p: 1
  o(): void
}
type T1 = 1
type T2 = {
  m(): void
  n(): void
}
enum E1 { A }
enum E2 {
  A,
}
declare enum E3 {}
const enum E4 {}
namespace N1 {
  const a = 1
  foo()
}
declare module 'm' {
  function f(): void
  function f(x: 1): void
  const a: 1
}
export const e1 = 1
export const e2 = {
  a: 1,
}
export * from 'z'
export { c1 }
export type { T1 }
export function e3() {}
export default class {}
export interface E5 {}
{
  foo()
}
{}
;
label: foo()
foo() // trailing
// own line
foo()
/* before */ foo()

/* block

   comment */
foo()


foo() /* a */

/* b */
const ñ = '𝒳'; const é = 1; foo()
foo(
  1
); foo()
declare function df(): void
declare function dg(): void
declare global {}
async function f4() {
  await foo
  return await foo
}
const fn = function () {
  "directive"
  foo()
}
const arrow = () => {
  foo(); return 1
}
