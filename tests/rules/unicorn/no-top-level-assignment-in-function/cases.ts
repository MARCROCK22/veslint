import imported, * as all from 'module';
import {named} from 'module';
declare const object: any, list: any[];
let a: any, b: any = 1, {c, d = 2, ...rest}: any = object, [e]: any = list;
var v: any;
const constant: any = 1;
function declared() {}
class Declared {}
enum Enum { a }
namespace Space { export let inner: any; inner = 1; function f() { inner = 2; v = 3; } }
type Type = string;

a = 1;
v++;
for (a of list) ;

function write(parameter: any) {
	a = b = 1;
	c++, --d;
	({a, b: [c], ...rest} = object);
	[e, v = a] = list;
	for (a in object) ;
	for (v of list) ;
	(a as any) = 1;
	a! += 1;
	(<any>a) ||= 1;
	parameter = 1;
	constant = 2;
	imported = 1;
	named = 1;
	all = 1;
	declared = write;
	Declared = Declared;
	Enum = Enum;
	object.a = 1;
	undeclared = 1;
	a, a.b = 1, a[b = 1] = 2;
	{
		let a: any;
		a = 1;
	}
	var v2: any;
	v2 = 1;
}
const arrow = (x: any = (a = 1)) => a = 2;
const expression = function named() { named = 1; a = 3; };
class A {
	[(a = 1)]() {}
	field = (a = 1);
	arrow = () => (a = 1);
	static { a = 1; (() => { a = 2; })(); }
	method() { a = 1; }
	get x() { return a++; }
	constructor(private p = (a = 1)) {}
}
if (a) {
	var hoisted: any = 1;
	let block: any;
	(() => { hoisted = 1; block = 1; })();
}
(() => { var é: any; é = 1; a = é; })();
export default function () { a = 1; }
