import type { Something } from './none';

export function zeta() {}
function alpha() {}
export interface Shape { a: 1 }
type Alias = Something;
interface Before { b: Alias }
enum Late { a = 1 }
export enum Exported { b = 1 }
declare enum Ambient { c }
class Second {}
class First extends Second {}
export class Third {}
declare class Declared {}
declare function outside(): void;

const splits = 1;

function second() {}
// comment of first
function first() {} // after first
/** documented */
export default class Named {}
class Unnamed {}

alpha(); second(); zeta(); first(); outside();

enum B { b = 1 }
enum A { a = B.b }
class Uses { static value = Used.other; method(): Later { return new Later(); } }
class Used { static other = 1; }
class Later {}

namespace Space {
  export type Z = 1;
  export type Y = 2;
  export namespace Inner {
    interface D {}
    interface C {}
  }
}
declare module 'other' {
  function b(): void;
  function a(): void;
}

export function overloaded(value: string): void;
export function overloaded(value: number): void;
export function overloaded(value: unknown): void {}
export function another() {}

export { splits, first, Before, Late, First, A, Uses, Unnamed, Space, Ambient, Declared };
type Last2 = 1; type Last1 = 2
// eslint-disable-next-line perfectionist/sort-modules
type Last0 = 3;
export type { Last0, Last1, Last2 };
