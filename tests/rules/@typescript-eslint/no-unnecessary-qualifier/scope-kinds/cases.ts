// The scopes checker.getSymbolsInScope takes the locals of, and their order.
namespace Scopes {
  export type T = string;
  export type K = 'a';
  export const v = 1;
  export const error = 'e';
  export const local = 2;
  export function fn(): number { return 1; }
  export class Klass { a = 1; }
  export interface Shape { a: number }
  export enum Color { Red }

  // Type parameters, and the ones a static member does not see
  export class Generic<T> {
    member(): Scopes.T { return '' as never; }
    static member(): Scopes.T { return ''; }
    static field: Scopes.T = '';
    nested = <K,>(a: K, b: Scopes.K): unknown => [a, b];
  }
  export type Mapped = { [K in 'x']: Scopes.K };
  export type Inferred<A> = A extends (infer T)[] ? Scopes.T : Scopes.K;
  export type Signature = <T>(a: T) => Scopes.T;
  export interface Methods<K> { method<T>(a: T): Scopes.T; [key: string]: Scopes.K | unknown }

  // Blocks, loops, catch clauses and class static blocks
  export function blocks(list: number[]): unknown {
    {
      const v = 2;
      void [v, Scopes.v];
    }
    void Scopes.v;
    for (const v of list) void [v, Scopes.v];
    for (let local = 0; local < 1; local++) void Scopes.local;
    try { void Scopes.error; } catch (error) { void [error, Scopes.error]; }
    try { void 0; } catch { void Scopes.error; }
    switch (list.length) {
      case 1: { void Scopes.local; break; }
      default: { const local = 3; void [local, Scopes.local]; }
    }
    void Scopes.fn();
    label: { void Scopes.v; break label; }
    return Scopes.Color.Red;
  }
  export function hoisted(): unknown {
    if (Scopes.v) { var local = 1; }
    return [Scopes.local, local];
  }
  export class Blocks {
    static { const v = 1; void [v, Scopes.v]; }
    static { void Scopes.v; }
    v = Scopes.v;
    [Scopes.error] = 1;
  }

  // Names of expressions
  export const named = class Klass { b = Scopes.Klass; };
  export const other = class Other { b = Scopes.Klass; };
  export const namedFunction = function fn(): unknown { return Scopes.fn; };
  export const objectMethod = { fn(): unknown { return Scopes.fn; }, get v(): number { return Scopes.v; } };

  // Interfaces, enums and namespaces inside
  export namespace Color2 {
    export const Color = 1;
    export const a = Scopes.Color.Red;
    export const b: Scopes.Color = 0;
  }
  export namespace Deep {
    export namespace Deeper {
      type Shape = 1;
      export const a: Scopes.Shape = { a: 1 };
      export const b: Shape = 1;
      export const c = Scopes.Klass;
    }
  }
  export interface Heritage extends Scopes.Shape { b: Scopes.Color }
  export class Extended extends Scopes.Klass implements Scopes.Shape {}
  export type Query = typeof Scopes.v;
  export const __proto = 1;
  export const __underscored = 2;
  export const underscored = [Scopes.__proto, Scopes.__underscored];
  export const $dollar = 3, π = 4;
  export const unicode = [Scopes.$dollar, Scopes.π];
}
declare module 'augmented' {
  export const inside: number;
  export const again: typeof import('augmented').inside;
}
declare namespace Ambient {
  const implicit: number;
  type Implicit = Ambient.Alias;
  type Alias = typeof Ambient.implicit;
  let name: Ambient.Implicit;
}
declare namespace Ambient {
  export {};
  type Hidden = Ambient.Alias;
  export type Shown = Ambient.Hidden2;
  export type Hidden2 = 1;
}
declare global { namespace Globals { type name = 1; const parent: Globals.name; } }
void Scopes;
export {};
