// The signatures of the two types, and where a value goes back to the inference of a call.
declare const plain: (a: string) => void;
declare const optional: (a?: string) => void;
declare const withDefault: { (a: string, b?: number): string };
declare const overloads: { (a: string): string; (a: number): number };
declare const swapped: { (a: number): number; (a: string): string };
declare const generic: <T>(a: T) => T;
declare const constructor1: new (a: string) => Date;
declare const nested: (a: (b: string) => void) => (c: number) => void;
declare const object: { a: { b: string } };
declare const method: { run(a: string): void };
declare const readonlyObject: { readonly a: string };
interface Recursive { next(): Recursive; value: string }
interface Recursive2 { next(): Recursive2; value: string }
declare const recursive: Recursive;
type AliasFunction = (a: string) => void;
export const signatures = [
  plain as (a: string) => void,
  plain as (b: string) => void,
  plain as (a?: string) => void,
  plain as (a: string) => undefined,
  plain as AliasFunction,
  plain as (a: any) => void,
  optional as (a?: string) => void,
  optional as (a: string | undefined) => void,
  optional as (a: string) => void,
  withDefault as (a: string, b?: number) => string,
  withDefault as (a: string) => string,
  overloads as { (a: string): string; (a: number): number },
  overloads as { (a: number): number; (a: string): string },
  swapped as typeof overloads,
  overloads as (a: string) => string,
  generic as <T>(a: T) => T,
  generic as <U>(a: U) => U,
  constructor1 as new (a: string) => Date,
  constructor1 as new (b: string) => Date,
  constructor1 as new () => Date,
  nested as (a: (b: string) => void) => (c: number) => void,
  nested as (a: (b: number) => void) => (c: number) => void,
  object as { a: { b: string } },
  object as { a: { b: string; c?: string } },
  method as { run(a: string): void },
  method as { run: (a: string) => void },
  readonlyObject as { a: string },
  readonlyObject as { readonly a: string },
  readonlyObject as Readonly<{ a: string }>,
  recursive as Recursive2,
  recursive as unknown as Recursive2,
];
declare function infer<T>(value: T): T;
declare function inferCallback<T>(callback: () => T): T;
declare function take(value: string | number): void;
declare function takeCallback(callback: () => string | number): void;
declare const text: string;
declare const maybe: string | undefined;
export const calls = [
  infer(text as string), infer<string>(text as string), take(text as string), take(text as string | number),
  inferCallback(() => text as string), inferCallback(() => { return text as string; }),
  inferCallback(() => { take(text as string); return 1; }), inferCallback(() => { void (text as string); }),
  inferCallback(function () { return text as string; }), inferCallback(() => () => text as string),
  inferCallback(() => { const inner = () => { return text as string; }; return inner(); }),
  takeCallback(() => text as string), takeCallback(() => { return text as string | number; }),
  infer(take(text as string)), infer({ a: text as string }), infer([take(text as string), text as string]),
  new Set([text as string]), new Set<string>([text as string]), new Map([[text as string, 1]]),
  [text].map(x => x as string), [text].map(x => { return x as string; }), infer((text as string).length),
  infer(maybe!), infer(maybe as string), infer((maybe as string | undefined) ?? ''),
];
export function variables<T, U extends string | null, V extends {}>(t: T, u: U, v: V) {
  const a: T = t!;
  const b: NonNullable<T> = t!;
  const c: {} | null = t!;
  const d: U = u!;
  const e: V = v!;
  take(u!);
  return [a, b, c, d, e, t! as T, v as V, [t!].length, (t as T & {}) as {} & T];
}
export function intersections<T extends object, U extends object>(t: T & U, f: T & (() => void)) {
  return [t as U & T, t as T & U, f as (() => void) & T, f as T & (() => void)];
}
