import getDefault, { getValue, getFunction, getValue as setValue, type getType } from './values';
import * as getNamespace from './values';
import getRequired = require('./values');
import type getTypeOnly from './values';
import type { getValue as getValueType } from './values';
declare const any: any, unknown: unknown;

// Verbs and names.
const getUser = 1, setUser = 'a', unsetUser = {}, deleteUser = [], addUser = null, removeUser = true, destroyUser = 1n, createUser = /a/;
const get = 1, getuser = 2, getter = 3, get_user = 4, get1 = 5, getÉ = 6, GetUser = 7, settings = 8, unsetX = 9, createDate = new Date(), address = 1;
let getLater: string;
var getVar = 1; var getVar = 2;

// Callable, unknown and mixed types.
const getA = () => 1, getB = function () {}, getC = class {}, getD = Date, getE = any, getF = unknown, getG = undefined, getH: never = any;
const getI: Function = any, getJ: CallableFunction = any, getK: NewableFunction = any, getL: { (): void } = any, getM: { new (): Date } = any;
const getN: (() => void) | undefined = any, getO: (() => void) | string = any, getP: string | null = any, getQ: null | undefined = any, getR: any | string = any;
const getS: (() => void) & { a: 1 } = any, getT: { a: 1 } & { b: 2 } = any, getU: string & {} = any, getV: object = any, getW: {} = any, getX: Promise<() => void> = any;
const getY: Date | RegExp = any, getZ: (() => void) | Date = any;
class Caller { static create() { return new Caller(); } }
interface Callable { (): void } interface Extended extends Callable { a: 1 } interface FakeFunction { a: 1 }
const getAA: Callable = any, getBB: Extended = any, getCC: typeof Caller = any, getDD: FakeFunction = any, getEE = Caller.create, getFF = Caller.create();
const getGG = getUser, getHH = [() => 1], getII = getHH[0], getJJ = async () => 1, getKK = getJJ(), getLL = Symbol('a'), getMM = `a`;
function generic<T, U extends string, V extends () => void, W extends T, X extends U | V, Y extends any>(getT1: T, getU1: U, getV1: V, getW1: W, getX1: X, getY1: Y, getZ1: T & U, getA1: T | U, getB1: U[], getC1: keyof T, getD1: T[keyof T]) {}
type Recursive = { a: Recursive } | string; declare let getRecursive: Recursive;
const getRecursive2: Recursive = any;
type Missing = DoesNotExist; const getMissing: Missing = any, getMissing2 = doesNotExist;

// Patterns.
const { getP1 } = any as { getP1: string }, { a: getP2 } = any as { a: string }, { a: getP3 = 1 } = any as { a?: number }, { a: { b: getP4 }, ...getP5 } = any as { a: { b: string }; c: 1 };
const [getP6, [getP7], ...getP8] = any as [string, [number], ...string[]];
const { getP9 = 1 } = any as { getP9?: number }, { a: getP10 } = any as { a: () => void };

// Parameters.
function f(getX: string, { a: getX1, getX2 }: { a: string; getX2: string }, [getX3] = ['a'], getX4 = 1, getX5?: string, ...getX6: string[]) {}
const g = (getX: () => void, getX1: string) => 1, h = function (this: Date, setX: Date) {};
class Parameters { constructor(private getX: string, public setX: () => void, readonly addX = 1) {} method(getX: string) {} set getY(createX: string) {} }
declare function declared(getX: string): void;
type Typed = (getX: string) => void;
abstract class AbstractMethod { abstract method(getX: string): void; overload(getX: string): void; overload(getX: any) {} }

// Fields.
class Fields { getX = 1; #getX = 2; static setX = 'a'; getY = () => 1; 'getZ' = 1; ['getW'] = 1; [getUser] = 1; accessor addX = 1; accessor #addX = 1; getLater?: string; getMethod() {} get getAccessor() { return 1; } declare getDeclared: string; getAny: any; getTyped!: Date; getOptional?: () => void; }
abstract class AbstractFields { abstract getX: string; abstract accessor getY: string; getZ = 1; }
declare class DeclaredFields { getX: string; }
const object = { getX: 1, getY() {} };

// Enums, imports, declarations and modules.
enum getEnum { A } const enum getConstEnum { A } declare enum getDeclaredEnum { A } enum Plain { getMember = 1 }
declare const getDeclared: string; declare let getDeclared2: string, getDeclared3: () => void;
declare module 'getModule' { const getX: string; export class A { getX: string; } }
declare global { const getGlobal: string; }
namespace getNamespaced { export const getX = 1; export declare const getY: string; }
declare namespace Ambient { const getX: string; enum getE { A } }
type getAlias = string; interface getInterface {} class getClass {} function getFunctionDeclaration() {}

for (const getX of [1]) {} for (const getX of [() => 1]) {} for (const getX in {}) {} for (let getI = 0; ;) break;
try {} catch (getError) {}
using getResource = any as Disposable;
export const getExported = 1;
// eslint-disable-next-line unicorn/no-non-function-verb-prefix
const getDisabled = 1;
