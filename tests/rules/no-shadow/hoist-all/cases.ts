// Shadowing in nested scopes: functions, blocks, catch clauses, loops, arrows and methods.
const outer = 1;
function shadowsInFunction() {
  const outer = 2;
  return outer;
}
{
  const outer = 3;
  void outer;
}
try {
  void 0;
} catch (outer) {
  void outer;
}
for (const outer of [1]) {
  void outer;
}
const arrow = (outer: number) => outer;
class WithMethod {
  method(outer: string) {
    return outer;
  }
  static staticMethod() {
    const outer = 4;
    return outer;
  }
}
function parameters(first: number, second = first) {
  return function inner(first: string) {
    return [first, second];
  };
}

// The name of a function or class expression on its own initializer.
var named = function named() {};
const conditional = Math.random() ? function conditional() {} : null;
const logical = null || class logical {};
const wrapped = String(function wrapped() {});
const inTest = (function inTest() {}) ? 1 : 2;

// Types and values with the same name.
type Shape = { kind: string };
function usesShape() {
  const Shape = 1;
  return Shape;
}
const value = 1;
function typed() {
  type value = string;
  const x: value = '';
  return x;
}
interface Merged {
  a: string;
}
function mergedInside() {
  interface Merged {
    b: string;
  }
  const m: Merged = { b: '' };
  return m;
}

// Function type parameters named like a value.
const param = 1;
type Callback = (param: string) => void;
type Constructor = new (param: string) => object;
interface Signatures {
  (param: string): void;
  new (param: string): Signatures;
  method(param: string): void;
}
declare function declared(param: string): void;
abstract class Overloads {
  overload(param: string): void;
  overload(param: string) {
    return param;
  }
  abstract abstractMethod(param: number): void;
}
type Shadow = (Shape: number) => void;

// Generics: a static method may reuse the class's type parameter name.
class Generic<T> {
  static create<T>(value: T) {
    return value;
  }
  method<T>(value: T) {
    return value;
  }
}
function genericFunction<T>() {
  return function inner<T>(value: T) {
    return value;
  };
}

// Type-only imports merged in a declared module.
import type { External } from 'external-module';
declare module 'external-module' {
  interface External {
    extra: string;
  }
  type Alias = External;
}
import { ValueImport } from 'value-module';
declare module 'value-module' {
  interface ValueImport {}
}

// Hoisting: a later declaration of the outer name.
function beforeFunction() {
  const later = 1;
  const laterType = 2;
  const laterVariable = 3;
  const laterClass = 4;
  return [later, laterType, laterVariable, laterClass];
}
function later() {}
type laterType = string;
let laterVariable = 5;
class laterClass {}

// Initializers and the calls in them (ignoreOnInitialization).
const initialized = [1].map(initialized => initialized);
const object = { run: () => [1].map(function (object) { return object; }) };
const deep = [1].filter(() => {
  const deep = 1;
  return deep;
});
const notInCall = () => {
  const notInCall = 1;
  return notInCall;
};
const [destructured = [1].map(destructured => destructured)] = [];
const method = [{ m(method: number) { return method; } }];

// Globals and lib names (builtinGlobals).
function shadowsGlobals() {
  const Object = 1;
  const Promise = 2;
  const name = 'x';
  const document = 3;
  return [Object, Promise, name, document];
}
const NaN = 0;

// Classes, enums and namespaces.
class Duplicate {
  method() {
    class Duplicate {}
    return Duplicate;
  }
}
enum Color {
  Red,
}
function enums() {
  const Color = 1;
  const Red = 2;
  return [Color, Red];
}
namespace Space {
  export const outer = 5;
  namespace Space {}
}

// `this` parameters and allowed names.
function withThis(this: Window) {
  return function nested(this: Window) {};
}
const allowed = 1;
function useAllowed() {
  const allowed = 2;
  return allowed;
}

// Global augmentations are ignored.
declare global {
  interface Window {
    outer: number;
  }
  var param: number;
}

export { Generic, Overloads, WithMethod, arrow, conditional, deep, destructured, genericFunction, initialized, logical, method, named, notInCall, object, parameters, shadowsGlobals, shadowsInFunction, typed, usesShape, mergedInside, withThis, useAllowed, beforeFunction, enums, inTest, wrapped, value };
export type { Callback, Constructor, Signatures, Shadow, External, ValueImport, laterType };
// typescript-eslint 8.72: an enum member named like an enum of the upper scope gets noEnumShadow.
enum Shadowed {
  X,
}
enum Shadowing {
  Shadowed = 1,
  Y = Shadowed,
}
namespace Merged {
  export const a = 1;
}
enum Merged {
  B = 2,
}
enum Other {
  Merged = 3,
}
function inFunction() {
  const Shadowed = 1;
  return Shadowed;
}
export { Shadowing, Other, inFunction };

// What ESLint's own rule does in another way.
class StaticMembers<T> {
  static method<T>(a: T) {}
  static field = <T,>(a: T) => a;
  static func = function <T>(a: T) {};
  static klass = class<T> {};
  static nested = [<T,>(a: T) => a];
  instance = <T,>(a: T) => a;
  static accessor acc = <T,>(a: T) => a;
  static get getter() { return <T,>(a: T) => a; }
  static { function inBlock<T>(a: T) {} }
}
function outerGeneric<U>() { return class { static method<U>(a: U) {} other<U>(a: U) {} }; }
type GenericAlias<V> = <V>(a: V) => V;
type Inferred<W> = W extends infer W ? W : never;
type MappedType<X> = { [X in string]: X };
interface GenericInterface<Y> { method<Y>(a: Y): void; new <Y>(a: Y): Y }
const viaNew = new Promise((viaNew: any) => viaNew(1));
const viaNewArrow = new Map([[1, (viaNewArrow: any) => viaNewArrow]]);
const viaTagged = String.raw`${(viaTagged: any) => viaTagged}`;
const viaImport = import(((viaImport: any) => viaImport) as any);
const viaChain = [1]?.map(viaChain => viaChain);
const { viaDefault = new Set([(viaDefault: any) => viaDefault]) } = {} as any;
for (const viaFor of new Set([(viaFor: any) => viaFor])) {}
for (const viaForCall of [1].map(viaForCall => viaForCall)) {}
function thisByName(this: string) { return function (this: number) { return () => { type self = 1; }; }; }
declare const fnValue: number;
type FnOverValue = (fnValue: string) => void;
function fnOverParameter(p: number) { type F = (p: string) => void; type G = new (p: string) => void; let h: { m(p: string): void }; }
class Bodyless { method(fnValue: string): void; method(fnValue: string) {} constructor(fnValue: string); constructor(fnValue?: string) {} abstractLike?(fnValue: string): void }
declare class DeclaredClass { method(fnValue: string): void }
declare namespace DeclaredSpace { function fnValue(): void; const Shape: number; class Merged {} }
namespace InnerSpace { export type Shape = 1; export interface Merged {} export const fnValue = 1; export function param(param: number) {} export enum Color { Red } }
import { type Inline, type Renamed as Local, Both } from 'inline-module';
import type Default from 'default-module';
import type * as Star from 'star-module';
import Required = require('required-module');
import type RequiredType = require('required-module');
declare module 'inline-module' { interface Inline {} interface Local {} interface Renamed {} interface Both {} function f(Inline: string): void; }
declare module 'default-module' { interface Default {} namespace Nested { interface Default {} } }
declare module 'star-module' { namespace Star {} type Default = 1; }
declare module 'required-module' { interface Required {} interface RequiredType {} }
namespace inlineModule { interface Inline {} type Star = 1; }
function typeImports() { type Inline = 1; const Local = 1; const Default = 2; interface Both {} const Star = 1; const RequiredType = 1; const Required = 2; }
enum EnumOuter { fnValue, EnumOuter }
enum EnumInner { Shape = 1, Color, later }
const classExpression = class classExpression { method(classExpression: any) {} };
const classOther = class Merged {};
const parenthesized = (function parenthesized() {});
const asserted = function asserted() {} as any;
const nonNull = (function nonNull() {})!;
const comma = (0, function comma() {});
const assignedLater = (value || function assignedLater() {}) && class assignedLater {};
let { fromPattern = function fromPattern() {} } = {} as any;
function hoisted() { const laterEnum = 1; type LaterInterface = 1; const LaterInterface = 1; function laterVar() {} var laterNamespace; let laterImport; }
enum laterEnum {}
interface LaterInterface {}
var laterVar = 1;
namespace laterNamespace { export const x = 1; }
import laterImport from 'later';
label: for (const value in {}) { switch (value) { case 'a': let value; } }
try {} catch ({ message: value, stack: [param] }) { var fnValue; }
function useBeforeDefine(a = () => { var fnValue; }, fnValue) { { let a; } }
