// Interfaces and aliases that nobody uses go away whole; what is used is only reported.
import { _used, unused, type Kept } from './other';
import _default, { alone } from './other';
import * as _namespace from './other';
_used();
_default();
_namespace._used();
interface Alone { a: string }
interface Lines {
  a: string;
  b: Kept;
}
type Alias = string;
type LongAlias =
  | 'a'
  | 'b';
type First = 1; type Second = 2;
/* before */ type Commented = 1;
type After = 1; // after
  type Indented = { a: string };
declare interface DeclaredInterface {}
declare type DeclaredAlias = 1;
interface Merged { a: string }
interface Merged { b: string }
interface _Ignored {}
type _UsedType = string;
export const usesIgnored: _UsedType = '';
interface Recursive { next: Recursive | null }
type RecursiveAlias = { next?: RecursiveAlias };
interface Generic<T> { a: string }
type Mapped = { [K in 'a' | 'b']: string };
class Both {}
interface Both { a: string }
const value = 1;
type value = string;
enum Unused { A }
namespace Space {
  interface Inside {}
  type InsideAlias = 1;
  export type Exported = string;
}
function outer() {
  interface Local {}
  type LocalAlias = 1;
  if (1) { type InBlock = 1; }
  type É = 'é'; type AfterÉ = 1;
}
switch (1) {
  case 1: type InCase = 1; break;
}
declare module 'm' {
  interface InModule {}
  type InModuleAlias = 1;
}
declare global {
  interface InGlobal {}
}
type Last = 1
