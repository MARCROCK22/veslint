declare const a: boolean, b: boolean, c: boolean;
declare const value: string | number | boolean | null;
declare const kind: 'a' | 'b' | 'c' | 'd';
declare const point: { type: 'x' | 'y' | 'z'; n: number };
declare function use(...all: unknown[]): number;

// The branches next to each other.
const both = a ? (b ? 1 : 2) : 2;
const either = a ? 1 : b ? 1 : 2;
const bothNot = a ? (b ? 2 : 1) : 2;
const eitherNot = a ? 1 : b ? 2 : 1;
const lowered = (a || c) ? (b || c ? 'ñ' : '😀') : '😀';
const arrows = a ? (b ? () => 1 : 2) : 2;
const comments = a ? /* keep */ (b ? 1 : 2) : 2;
const kept = a ? (b /* keep */ ? 1 : 2) : 2;
const keptInside = a ? (b ? use(/* keep */) : 2) : 2;
const sequence = a ? ((b, c) ? 1 : 2) : 2;
const assigned = a ? ((b as boolean) ? 1 : 2) : 2;
const effects = a ? (use() ? 2 : 1) : 2;
const equal = a ? (b === c ? 2 : 1) : 2;
const greater = a ? 1 : use() > 2 ? 2 : 1;
const nullish = a ? 1 : (value ?? b) ? 1 : 2;
const nullishNot = a ? 1 : (value ?? b) ? 2 : 1;
const different = a ? (b ? 1 : 2) : 3;
const inTest = (a ? (b ? 1 : 2) : 2) ? 1 : 2;

// Chains.
const chain = kind === 'a' ? 1 : kind === 'b' ? 2 : kind === 'c' ? 1 : 3;
const chainLast = kind === 'a' ? 1 : kind === 'b' ? 2 : kind === 'c' ? 3 : 1;
const chainOr = kind === 'a' || kind === 'b' ? 1 : kind === 'c' ? 2 : 1;
const chainSame = kind === 'a' ? 1 : kind === 'a' ? 2 : 1;
const chainComputed = point['type'] === 'x' ? 1 : point.type === 'y' ? 2 : point[`type`] === 'z' ? 1 : 3;
const chainNested = kind === 'a' ? (kind === 'a' ? 1 : 4) : kind === 'b' ? 2 : 4;
const chainNestedNot = kind === 'a' ? (use(kind) ? 4 : 1) : kind === 'b' ? 2 : 4;
const chainPure = kind === 'a' ? (b ? 4 : 1) : kind === 'b' ? 2 : 4;
const typeOf = typeof value === 'string' ? 1 : typeof value === 'number' ? 2 : typeof value === 'boolean' ? 1 : 3;
const zero = value === 0 ? 1 : value === -0 ? 2 : 1;
const big = value === 0 ? 1 : value === '0' ? 2 : 1;
const chainComment = kind === 'a' ? 1 : kind === 'b' ? 2 : /* keep */ kind === 'c' ? 1 : 3;
const chainKept = kind === 'a' /* keep */ ? 1 : kind === 'b' ? 2 : kind === 'c' ? 1 : 3;
const reversed = 'a' === kind ? 1 : 'b' === kind ? 2 : 1;
const wrapped = (kind as string) === 'a' ? 1 : kind! === 'b' ? 2 : 1;
const and = kind === 'a' && b ? 1 : kind === 'b' && use() ? 2 : 1;
const andPure = kind === 'a' && b ? 1 : kind === 'b' && c ? 2 : 1;

// Guards.
interface Circle { kind: 'circle'; r: number }
interface Square { kind: 'square'; s: number }
interface Maybe { kind?: 'maybe'; m: number }
type Shape = Circle | Square | Maybe;
declare const shape: Shape;
declare function isCircle(shape: Shape): shape is Circle;
declare function isSquare(shape: Shape): shape is Square;
declare function isMaybe(shape: Shape): shape is Maybe;
declare function isGeneric<T extends Shape>(shape: Shape | T): shape is Circle;
declare function isString(v: unknown): v is string;
declare function isNumber(v: unknown): v is number;
declare function isOne(v: unknown): v is 1 | 2;
declare function isThree(v: unknown): v is 3;
declare function isNull(v: unknown): v is null;
declare function isUndefined(v: unknown): v is undefined;
declare function isBoolean(v: unknown): v is boolean;
declare function isTrue(v: unknown): v is true;
declare function isFalse(v: unknown): v is false;
declare function isSymbol(v: unknown): v is symbol;
declare function isBigInt(v: unknown): v is bigint;
declare function isAny(v: unknown): v is any;
declare function overloaded(v: unknown): v is string;
declare function overloaded(v: unknown, w: number): v is number;
declare function asserts(v: unknown): asserts v is string;
const guards = isCircle(shape) ? 1 : isSquare(shape) ? 2 : 1;
const guardsMaybe = isCircle(shape) ? 1 : isMaybe(shape) ? 2 : 1;
const guardsGeneric = isGeneric(shape) ? 1 : isSquare(shape) ? 2 : 1;
const primitives = isString(value) ? 1 : isNumber(value) ? 2 : 1;
const literals = isOne(value) ? 1 : isThree(value) ? 2 : 1;
const literalOfBase = isOne(value) ? 1 : isNumber(value) ? 2 : 1;
const nulls = isNull(value) ? 1 : isUndefined(value) ? 2 : 1;
const booleans = isTrue(value) ? 1 : isFalse(value) ? 2 : 1;
const booleanBase = isBoolean(value) ? 1 : isFalse(value) ? 2 : 1;
const others = isSymbol(value) ? 1 : isBigInt(value) ? 2 : isBoolean(value) ? 1 : 3;
const anys = isAny(value) ? 1 : isString(value) ? 2 : 1;
const overloads = overloaded(value) ? 1 : isNumber(value) ? 2 : 1;
const subjects = isString(value) ? 1 : isNumber(kind) ? 2 : 1;
const members = isString(point.type) ? 1 : isNumber(point['type']) ? 2 : 1;
const optional = isString?.(value) ? 1 : isNumber(value) ? 2 : 1;
const nestedGuard = isCircle(shape) ? (isSquare(shape) ? 3 : 4) : isSquare(shape) ? 2 : 4;

// Local guards.
const isA = (x: string) => x === 'a';
function isB(x: string) {
  return x === 'b';
}
let isC = (x: string) => x === 'c';
isC = isA;
const isD = async (x: string) => x === 'd';
const isE = (x = '') => x === 'e';
const { isF } = { isF: (x: string) => x === 'f' };
const isG = function (x: { type: string }) {
  return x.type === 'g';
};
const isH = (x: string) => use(x) === 1 && x === 'h';
const isI = (x: string): x is 'i' => x === 'i' || x === 'j';
const locals = isA(kind) ? 1 : isB(kind) ? 2 : 1;
const localsLet = isA(kind) ? 1 : isC(kind) ? 2 : 1;
const localsAsync = isA(kind) ? 1 : isD(kind) ? 2 : 1;
const localsDefault = isA(kind) ? 1 : isE(kind) ? 2 : 1;
const localsPattern = isA(kind) ? 1 : isF(kind) ? 2 : 1;
const localsMember = isG(point) ? 1 : point.type === 'x' ? 2 : 1;
const localsEffect = isA(kind) ? 1 : isH(kind) ? 2 : 1;
const localsOr = isA(kind) ? 1 : isI(kind) ? 2 : 1;
const localsMixed = isA(kind) ? 1 : kind === 'b' ? 2 : isI(kind) ? 1 : 3;

// Without a semicolon before.
let text = 'a'
a ? (b ? [1] : 2) : 2
let other = 'b'
;(a || b) ? 1 : c ? 1 : 2
a ? b ? 1 : 2 : 2
function returned() {
  return a ? (b ? 1 : 2) : 2;
}
class Box {
  type = 'a';
  read() {
    return this.type === 'a' ? 1 : this.type === 'b' ? 2 : 1;
  }
}
