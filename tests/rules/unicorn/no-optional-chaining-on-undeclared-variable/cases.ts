// unicorn/no-optional-chaining-on-undeclared-variable

import type Imported from './a';
import { type Imported2, Imported3 } from './a';
import type { Imported4 } from './a';
declare const declared: any;
declare let declared2: any;
declare global { const inGlobal: any; }

missing?.a;
missing?.();
missing?.[1];
missing?.a.b;
missing?.a?.b;
missing.a?.b;
missing.a?.();
missing.a.b?.c;
missing[1]?.a;
missing()?.a;
missing().a?.b;
missing!?.a;
(missing as any)?.a;
(missing?.a)?.b;
(missing?.a).b;
(missing?.a as any)?.b;
(missing?.a)!.b;
missing?.a(missing2?.b);
missing`a`?.b;
(missing, 1)?.a;
(missing ?? 1)?.a;
new missing()?.a;
missing.a;
missing[missing2?.a]?.b;
!missing?.a;
typeof missing?.a;
typeof missing !== 'undefined' && missing?.a;
delete missing?.a;
declared?.a;
declared2?.();
inGlobal?.a;
hoisted?.a;
var hoisted: any;
later?.a;
let later: any;
fn?.();
function fn() {}
Imported?.a;
Imported2?.a;
Imported3?.a;
Imported4?.a;
window?.a;
globalThis?.a;
document?.a;
process?.a;
undefined?.a;
Array?.from;
Partial?.a;
HTMLElement?.a;
interface OnlyType {}
type OnlyType2 = 1;
class Class {}
enum Enum { A }
namespace Space { inside?.a; const inside = 1 as any; }
declare namespace TypeSpace { type A = 1; }
OnlyType?.a;
OnlyType2?.a;
Class?.a;
Enum?.A;
Space?.a;
TypeSpace?.a;
function parameters(a: any, { b }: any, ...c: any[]) {
	a?.a;
	b?.a;
	c?.a;
	d?.a;
	arguments?.length;
	this?.a;
}
function generic<T>() { T?.a; }
try {} catch (error) { error?.a; }
error?.a;
({ a: missing?.a, missing: missing3?.a });
class Fields { a = missing?.a; [missing?.b] = 1; static { missing?.c; } }
super2?.a;
