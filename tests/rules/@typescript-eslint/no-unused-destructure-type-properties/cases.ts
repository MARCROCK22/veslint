import type { ReactNode } from 'react';
const symbol: unique symbol = Symbol('s');
const other: unique symbol = Symbol('o');
const fixed = 'a';
declare const dynamic: 'a' | 'b';
declare const text: string;
declare const position: number;
declare const upper: Uppercase<string>;
declare const prefixed: `data-${string}`;
declare const source: any;

// Functions.
export function one({ a }: { a: string; b: number }) { return a; }
export function twoLines({ a }: {
  a: string;
  b: number;
  c?: boolean
}) {
  return a;
}
export const arrow = ({ a, b: renamed }: { a: string, b: number, c: boolean, }) => [a, renamed];
export const expression = function ({ a = 1 }: { a?: number; b(): void; b(x: string): void }) { return a; };
export function empty({}: { a: string; b: number }) {}
export function restElement({ a, ...rest }: { a: string; b: number }) { return [a, rest]; }
export function defaults({ a }: { a: string; b?: number } = { a: '1' }) { return a; }
export function defaultName({ a }: { a?: string; b: number } = source) { return a; }
export function defaultWeak({ a }: { a?: string; b: number; c?: string } = source as never) { return a; }
export function component({ children }: { children: ReactNode; title: string }) { return children; }
export function used({ a, b }: { a: string; b: number }) { return [a, b]; }
export function plain(a: { b: string }) { return a; }
export declare function declared({ a }: { a: string; b: number }): void;
export function overload({ a }: { a: string; b: number }): void;
export function overload({ a }: { a: string; b: number; c?: number }) { void a; }
class Service {
  constructor({ a }: { a: string; b: number }) { void a; }
  method({ a }: { a: string; b: number }, { c }: { c: number; d: string }) { return [a, c]; }
  set value({ a }: { a: string; b: number }) { void a; }
  static #hidden = ({ a }: { a: string; b: number }) => a;
  static read() { return Service.#hidden; }
}
abstract class Abstract {
  abstract method({ a }: { a: string; b: number }): void;
}
interface Contract {
  method({ a }: { a: string; b: number }): void;
}

// Variables.
const { a: first }: { a: string; b: number } = source;
const { a: second }: { a: string; b: number } = { a: '', b: 1 };
const { a: third }: { a: string; b: number } = Math.random() ? source : { a: '', b: 1 };
const { a: fourth }: { a: string; b: number } = (0, source as { a: string; b: number });
const { a: fifth }: { a: string; b?: number; c: string } = source;
const { a: sixth }: { a?: string; b: number } = source;
const { a: seventh }: { a?: string; b: number } = [{ a: '' }][0]!;
declare const { a: eighth }: { a: string; b: number };
let [ninth]: [{ a: string }, { b: string }] = source;

// Keys of every kind.
const { 'quoted-key': quoted, 1: numeric, 0x10: hex, [fixed]: computed }: {
  'quoted-key': string;
  "other-key": string;
  1: string;
  2: string;
  0x10: string;
  1e3: string;
  a: string;
  ['b']: string;
  [`c`]: string;
  [symbol]: string;
  [other]: string;
  readonly d: string;
  get e(): string;
  set e(value: string);
  new (): string;
  (): string;
} = source;
const { [symbol]: bySymbol }: { [symbol]: string; [other]: string; a: string } = source;
const { [dynamic]: byUnion }: { a: string; b: string; c: string } = source;
const { [text]: byText }: { a: string; 1: string; [symbol]: string } = source;
const { [position]: byNumber }: { a: string; 1: string; [symbol]: string; [key: number]: string } = source;
const { [upper]: byUpper }: { A: string; b: string; [key: Uppercase<string>]: string; [key: Lowercase<string>]: string } = source;
const { [prefixed]: byTemplate }: { 'data-a': string; 'aria-a': string; [key: `data-${string}`]: string; [key: `aria-${string}`]: string } = source;
const { [source]: byAny }: { a: string; [key: string]: string } = source;
const { [notDeclared]: byMissing }: { a: string; b: string } = source;
const { a: signature }: { [key: string]: string; [key: number]: string; [key: symbol]: string } = source;
const { 5: numberSignature }: { [key: string]: string; [key: number]: string } = source;
const { '5': textNumber }: { [key: string]: string; [key: number]: string } = source;
const { '05': notNumber }: { [key: string]: string; [key: number]: string } = source;
const { 'v1.5': template }: { [key: `v${number}`]: string; [key: `v${number}.${number}`]: string; [key: `${bigint}`]: string } = source;
const { '-12': bigintKey }: { [key: `${bigint}`]: string; [key: `${string}${string}x`]: string; [key: `${number}`]: string } = source;
const { Abc: capital }: { [key: Capitalize<string>]: string; [key: Uncapitalize<string>]: string; [key: Uppercase<Lowercase<string>>]: string } = source;
const { 'éa': accent, 'plain': plainKey }: { 'éa': string; 'ñ': string; plain: string; '\u0061b': string; [key: `é${string}`]: string } = source;
const { a: unionSignature }: { [key: string | number]: string; [key: symbol | `x${string}`]: string } = source;

// Nested patterns.
const { a: { b } }: { a: { b: string; c: string }; d: string } = source;
const { a: { b: deep = 1 } = {} }: { a?: { b?: number; c?: string } } = source;
const { a: twice, a: { b: again } }: { a: { b: string; c: string } } = source;
const { a: [firstItem, , { c: item }] }: { a: [string, number, { c: string; d: string }] } = source;
const [{ a: inTuple }, ...others]: [{ a: string; b: string }, ...{ a: string; b: string }[]] = source;
const [{ a: named }, { a: optional } = { a: '' }]: readonly [first: { a: string; b: string }, second?: { a: string; b?: string }] = source;
const { 0: { a: indexed }, length }: [{ a: string; b: string }, number?] = source;
const { [position]: { a: anyIndex } }: [{ a: string; b: string }, { a: string; b: string }] = source;
const [, { a: afterHole }, extra]: [string, { a: string; b: string }?] = source;
const { a: { x } }: { a: Record<'x' | 'y', string> } = source;

// Record.
const { a: recordKey }: Record<'a' | 'b' | "c", string> = source;
const { a: lastKey }: Record<'b' | 'c' | 'a', string> = source;
const { b: leading }: Record<
  | 'a'
  | 'b'
  | 'c', string> = source;
const { a: parenthesized }: Record<('a') | (('b')) | 1, { x: string }> = source;
const { a: commented }: Record<'a' /* why */ | 'b', string> = source;
const { a: single }: Record<'b', string> = source;
const { a: mixed }: Record<'b' | number | `x`, string> = source;
const { a: { x: value } }: Record<'a' | 'b', { x: string; y: string }> = source;
const { [dynamic]: dynamicRecord }: Record<'a' | 'b' | 'c', string> = source;
const { a: partialRecord }: Partial<Record<'a' | 'b', string>> = source;
type Local<K extends string, V> = { [key in K]: V };
const { a: localAlias }: Local<'a' | 'b', string> = source;

// Comments and separators around what goes away.
function comments({ a }: {
  // About a.
  a: string;
  // About b.
  b: number;
  c: number; // After c.
  d: number; /* after d */
  e: /* inside e */ number;
  /* before f */ f: number;
  g: number, h: number;
  i: number
  j: number
}) { return a; }
function joins({ a }: { a: string
  b: number
  (): void
  c: number
  <T>(): T
  d: number; (): string }) { return a; }
function sameLine({ a }: { b: number; a: string; c: number; get d(): string; set d(value) }) { return a; }
function accessors({ a }: {
  get b(): string;
  a: string;
  set b(value: string);
  c(): void; c(x: number): void;
}) { return a; }
function onlyOne({ a }: { b: number }) { return a; }

// Type parameters: what mentions them drives the inference of the callers.
export function generic<T, U>({ a }: { a: T; b: U; c: string; d: () => T }) { return a; }
export const genericArrow = <T,>({ a }: { a: string; b: T[]; c: number }) => a;
class Generic<T> {
  constructor({ a }: { a: string; b: T; c: number }) { void a; }
  method({ a }: { a: string; b: T; c: number }) { return a; }
}
export function genericRecord<T>({ a }: Record<'a' | 'b', T>) { return a; }
export function shadowed<T>({ a }: { a: string; b: <T>(x: T) => T; c: typeof source }) { return a as T; }

// Types that are not looked into.
type Props = { a: string; b: number };
const { a: alias }: Props = source;
const { a: union }: { a: string; b: number } | { a: string } = source;
const { a: intersection }: { a: string } & { b: number } = source;
const { a: array }: { a: string; b: number }[] = source;
const { a: parens }: ({ a: string; b: number }) = source;
declare namespace Ambient { const { a }: { a: string; b: number }; }
namespace Real { export const { a }: { a: string; b: number } = source; }
