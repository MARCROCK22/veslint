/* global declaredGlobal, usedGlobal: writable, offGlobal: off */
usedGlobal = 1;

// Imports: unused ones get a suggestion (or a fix with enableAutofixRemoval.imports).
import UnusedDefault from 'm1';
import { unusedNamed } from 'm2';
import * as unusedNamespace from 'm3';
import DefaultUsed, { namedUnused1, namedUnused2 } from 'm4';
import DefaultUnused, { namedUsed } from 'm5';
import { first, second, third } from 'm6';
import { a7, b7 } from 'm7';
import type { OnlyType } from 'm8';
import { typeofOnly } from 'm9';
import equalsUnused = require('m10');
import Both1, { both2 } from 'm11';
import {
  multi1,
  multi2,
} from 'm12';
export { DefaultUsed, namedUsed, second, b7 };
type FromTypeof = typeof typeofOnly;

// Variables: defined, assigned, used only as a type, used by themselves.
const unusedConst = 1;
let assigned = 1;
assigned = 2;
let incremented = 0;
incremented++;
let selfAssigned = 0;
selfAssigned = selfAssigned + 1;
let compound = 1;
compound += 1;
const onlyAsType = { a: 1 };
type UsesTypeof = typeof onlyAsType;
const usedConst = 1;
console.log(usedConst);
var _ignoredVar = 1;
const _usedIgnored = 2;
console.log(_usedIgnored);
let inLoop = 0;
for (const item of [1, 2]) {
  inLoop = item;
}
let laterRead = 0;
function writesLater() {
  laterRead = 1;
}
writesLater();

// Functions and parameters.
function unusedFunction() {}
function recursive(n: number): number {
  return recursive(n - 1);
}
function afterUsed(a: number, b: number, c: number) {
  return b;
}
function allUnused(x: number, _y: number) {}
function withDefault(d = 1, e: number) {
  return e;
}
function destructured({ p, q }: { p: number; q: number }, [r, _s]: number[]) {
  return p;
}
function rest(...args: number[]) {}
const arrow = (v: number, w: number) => w;
arrow(1, 2);
afterUsed(1, 2, 3);
allUnused(1, 2);
withDefault(1, 2);
destructured({ p: 1, q: 2 }, [1, 2]);
rest();
class WithMembers {
  constructor(private secret: number, unusedParam: number, public visible: number) {}
  set value(v: number) {}
  method(this: WithMembers, used: number, unused: number) {
    return used;
  }
}
new WithMembers(1, 2, 3);
declare function declared(param: number): void;
type Fn = (param: number) => void;
interface Sig {
  method(param: number): void;
}

// Catch clauses.
try {
  void 0;
} catch (error) {}
try {
  void 0;
} catch (_ignoredError) {}
try {
  void 0;
} catch ({ message }) {}

// Destructuring: rest siblings and arrays.
const { kept, dropped, ...others } = { kept: 1, dropped: 2, more: 3 };
console.log(kept, others);
const { alone } = { alone: 1 };
const [arrayFirst, _arraySecond, arrayThird] = [1, 2, 3];
console.log(arrayThird);
let reassignedArray = 0;
[reassignedArray] = [1];
let restTarget = 0;
let restOthers = {};
({ restTarget, ...restOthers } = { restTarget: 1 });
console.log(restOthers);

// Classes, enums, namespaces and types.
class UnusedClass {}
class WithStaticBlock {
  static {
    console.log('side effect');
  }
}
class SelfUse {
  static create() {
    return new SelfUse();
  }
}
enum UnusedEnum {
  A,
}
namespace UnusedNamespace {
  export const inner = 1;
}
type UnusedType = string;
interface UnusedInterface {
  recursive: UnusedInterface;
}
type Mapped = { [K in 'a']: number };
export type { Mapped };

// `using` declarations.
function resources() {
  using resource = { [Symbol.dispose]() {} };
}
resources();

// Declared namespaces and modules: their declarations are exported.
declare namespace Ambient {
  const declaredConst: number;
  function declaredFunction(): void;
  namespace Nested {
    interface Deep {}
  }
}
declare module 'ambient-module' {
  interface Augmented {}
  type Overridden = number;
}
declare module 'with-export' {
  interface Hidden {}
  export {};
}
declare global {
  interface GlobalAugmentation {}
}

// Every identifier inside the parameters of a signature or a setter counts as a use: the names of
// its type annotation (also a key of a type literal), not those of its return type.
const inSignature = 1;
type SignatureParam = (value: typeof inSignature) => void;
const inReturn = 1;
type SignatureReturn = (value: number) => typeof inReturn;
const key = 1;
type KeyInParam = (options: { key: string }) => void;
const inSetter = 1;
class Setter {
  set value(v: typeof inSetter) {}
}
export type { SignatureParam, SignatureReturn, KeyInParam };
export { Setter };

// For-in with a return.
function hasKeys(object: object) {
  for (const key in object) {
    return true;
  }
  return false;
}
hasKeys({});
// The report ends where the name would without its escapes.
const \u0061bc = 1;
function \u{62}cd(\u0065f: number) {}

export {};

// What only ESLint's own rule does.
namespace TypesOnly {
  const onlyQuery = 1; type Q = typeof onlyQuery; let q: Q; q;
  type Loop = Loop2; type Loop2 = Loop; interface Self { a: Self } type SelfAlias = { a: SelfAlias };
  function selfTyped(a: typeof selfTyped) {} class SelfClass { a: SelfClass; b = SelfClass; m() { SelfClass; } }
  enum SelfEnum { a, b = a, c = SelfEnum.a } enum Used { a } Used.a; declare enum DeclaredEnum { a }
  namespace Space { export const x = 1; const y = 2; export namespace Deep { const z = 1; } } namespace Space.Dotted { const w = 1; }
  function typeParameters<T, U extends T, V = U>(a: V) {} type Generic<A, B extends A> = B; interface GenericI<C> { m<D>(a: D, b: any): void; new <E>(f: any): any; <G>(h: any): void; [index: string]: any; (i: any): void }
  type Infer<X> = X extends (infer Y)[] ? 1 : X extends infer Z extends string ? Z : 1; type Mapped = { [K in 'a']: 1 }; type FnType = (a: any, b: any) => void; type CtorType = new (a: any) => void; type Pred = (a: any) => a is string;
  function overload(a: number): void; function overload(a: string, b: string): void; function overload(a: any, b?: any) { b; }
  declare function declaredFunction(a: any, b: any): void; declare const declaredConst: any; declare let declaredLet: any, declaredLet2: any; declare class DeclaredClass { constructor(a: any); m(b: any): void } declare namespace DeclaredSpace { const inDeclared: any; function f(a: any): void; }
  abstract class Abstract { abstract m(a: any): void; constructor(private p: any, readonly q: any, r: any, public s = 1) {} set setter(v: any) {} static set [`x`](v: any) {} m2(@value a: any) {} m3(this: any, b: any) {} }
  const setters = { set a(v) {}, get b() { return 1; }, set: (c: any) => {}, set d([v2]: any) {} }; const klass = class Named { static a = Named; }; const klass2 = class Named2 {}; const fn = function named() { named(); }; const fn2 = function named2() {};
  function merged() {} namespace merged { export const a = 1; } class Merged {} interface Merged {} type Both = 1; const Both = 1; let usedAsValue: Both; usedAsValue;
  export const exported = 1, { exported2, a: exported3 } = value; export function exportedF(a: any) {} export class ExportedC {} export enum ExportedE {} export type ExportedT = 1; export interface ExportedI {} export namespace ExportedN {} export import ExportedA = Space.x; import NotExported = Space.x; export declare const exportedD: any; export abstract class ExportedAbstract {} export let withFunction = function (a: any) {};
}
declare const value: any;
declare function call(...args: any[]): any;
import Equals = require('n1'); import type TypeEquals = require('n2'); import type TypeDefault from 'n3'; import type * as TypeStar from 'n4'; import { type InlineType, type InlineType2 as Renamed } from 'n5'; import { default as defaultNamed } from 'n6'; import { 'string name' as stringName } from 'n7'; import withAttributes from 'n8' with { type: 'json' }; import 'n9'; import {} from 'n10'; import type { OnlyOneType } from 'n11';
import d1, { n1 } from 'o1'; import d2, { n2, n3 } from 'o2'; import d3, * as s3 from 'o3'; import d4, { type n4 } from 'o4'; import d5 /* a */ , /* b */ { /* c */ n5 /* d */ , /* e */ } /* f */ from 'o5'; d1; d3; d4; d5;
import /* a */ d6 /* b */ from /* c */ 'o6'; import { /* a */ n6 /* b */ , /* c */ n7 /* d */ } from 'o7'; import { n8, n9, n10, } from 'o8'; n9; n6;
export { value as default2 }; export type { TypeDefault as Exported };
let reads = {
  a() { let a = 1; a = a + 1; let b = 1; b = b * b; let c = 1; c = (() => c)(); let d = 1; d = call(() => d); let e = 1; e = call(e); let f: any = 1; f = { g: () => f }; let g: any; g = function () { return g; }; let h = 1; h = (h, 1); let i = 1; i = 1 + (i += 1); },
  b() { let a = 1; a++; let b = 1; void b++; let c = 1; (c++, 1); let d = 1; (1, d++); let e = 1; e ||= 1; let f = 1; f &&= 1; let g = 1; g ??= 1; let h = 1; call(h += 1); let i = 1; (i as any)++; let j = 1; j! += 1; let k = 1; for (k++; ; k++) {} },
  c() { let a = 1; for (;;) { a = a + 1; } }, c2() { let a = 1; while (value) a = a + 1; }, c3() { let a = 1; call(() => { a = a + 1; }); }, c4() { let a: any; a = (yielded: any) => a; let b: any; b = new (class { m() { b; } })(); let c: any; c = call`${() => c}`; },
  d() { for (const a in value) return 1; for (const b of value) { return 1; } for (const c in value) { call(); return 1; } for (const d of value) {} let e; for (e in value) return 1; let f; for (f of value) { ; } for (var g in value) return 1; for (const { h } of value) return 1; for (const [i] of value) {} for (let j = 0; ;) {} for await (const k of value) {} },
  e() { function a() { a(); } const b = () => b(); const c = function () { c(); }; const d = () => { const e = () => d(); }; let f = () => { f = value; }; function g() { return () => g; } function h() { i(); } function i() { h(); } const j = value || (() => j()); },
  f(a: any, b: any, c: any) { b; }, g(a: any, b: any) {}, h({ a, b }: any, [c, d]: any, ...e: any) { a; }, i(a = 1, b = a) {}, j(a: any, b: any) { a = 1; }, k(this: any, a: any) {}, l: (a: any, b: any) => a, m: (a: any) => {}, n: a => {}, o: async a => {}, p: (a) => {}, q: call(1, a => {}), r: (a,) => {}, s: (/* c */ a /* d */, /* e */ b /* f */) => {},
  t() { try {} catch (e) {} try {} catch (e) { e; } try {} catch ({ a, b }) { a; } try {} catch ([c]) {} try {} catch {} try {} catch (e: unknown) { e = 1; } },
  u() { const { a, ...b } = value; const { c, ...d } = value; d; const { e: { f }, ...g } = value; g; const { h: i, ...j } = value; j; let k, l; ({ k, ...l } = value); l; const { [value]: m, ...n } = value; n; },
  v() { var a; if (value) var b; if (value) var c = 1; else var d = 1; while (value) var e; for (;;) var f = 1; label: var g; label2: { var h; } do var i; while (value) },
  w() { let a = 1, b = 2, c = 3; b; let d = 1, e = 2
    let f = 1
    ;[value] = value; let g = 1; 'string'; let h = 1
    'use'; { let i } let j; switch (value) { case 1: let k; break; case 2: { let l } let m } },
};
reads;
var { p1 } = value, { p2, p3 } = value, { p4: p5 } = value, { p6: p7, p8 } = value, { p9: { p10 } } = value, { p11: { p12 }, p13 } = value, { p14: [p15] } = value, { p16 = 1 } = value, { p17: p18 = 1 } = value, { p19 = 1, p20 } = value; p3; p8; p13; p20;
var [q1] = value, [q2, q3] = value, [, q4] = value, [q5, , q6] = value, [[q7]] = value, [[q8], q9] = value, [{ q10 }] = value, [...q11] = value, [q12, ...q13] = value, [q14 = 1] = value, [q15 = 1, q16] = value, [...[q17]] = value, [...{ length: q18 }] = value; q3; q6; q9; q12; q16;
var { r1 }: any = value; var [r2]: any[] = value; var r3!: any; var r4: any = 1, r5; var { r6, }: any = value; var { r7: r8, }: any = value; var [r9, ]: any = value; var { ...r10 }: any = value; var { r11: { r12: { r13 } } } = value; var [[[r14]]] = value; var { r15: { r16 = 1 } = {} } = value; var { r17: [r18, r19] } = value; r19; var { 'r20': r21, 1: r22, [value]: r23 } = value;
function params1({ a }: any) {} function params2([a]: any) {} function params3(...a: any) {} function params4(...[a]: any) {} function params5(a: any, { b }: any) { a; } function params6({ a }: any, b: any) { b; } function params7(a = 1) {} function params8(a: any, b = 1) { a; } function params9(a?: any) {} function params10(a: any, b?: any) { a; } function params11(a: any, ...b: any) { a; }
[params1, params2, params3, params4, params5, params6, params7, params8, params9, params10, params11];
class Removable {}
class Removable2 {} class Removable3 {}
function removable() {} 'string after';
async function removable2() {} async function* removable3() {}
value
class AfterNoSemicolon {}
value;
class AfterSemicolon {}
if (value) { class InBlock {} function inBlock() {} }
export default class DefaultClass {}
label: function labelled() {}
using resource = value; await using resource2 = value;
var \u{61}scaped = 1; var ñandú = 1, 日本 = 2;
// A parameter property is used, whatever its name.
export class NamedUndefined { constructor(private undefined: any, readonly other: any) {} }
export class PlainUndefined { constructor(undefined: any) {} }
