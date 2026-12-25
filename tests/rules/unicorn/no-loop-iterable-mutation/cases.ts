declare const a: boolean, unknown_: any;
declare function f(...values: unknown[]): number;
const array = [1, 2, 3];
const set = new Set([1, 2]);
const map = new Map<string, number>([['a', 1]]);
let mutable: number[] = [];
const object = {array, 'ñ': array, set, map};

for (const item of array) {
	array.push(item);
	array.splice(0, 1);
	array.map(value => value);
	array['pop']();
	array[`shift`]();
	array[item];
	array.add(item);
	(array as number[]).sort();
	array!.reverse();
	array?.push(1);
	f(() => array.push(1));
}
for (const item of array) if (item) array.unshift(item);
for (const [index, item] of array.entries()) {
	array.push(index);
	array.fill(item);
}
for (const key of array.keys()) array.copyWithin(key, 1);
for (const item of [...array]) array.push(item);
for (const item of array.slice()) array.push(item);
for (const item of set) {
	set.delete(item);
	set.add(item);
	set.delete(1);
	set.clear();
	set.push(item);
}
for (const item of set) {
	set.add(item);
	set.add(2);
}
for (const item of set) {
	if (a) {
		set.delete(item);
	}
	set.add(item);
}
for (const item of set) {
	if (a) {
		set.delete(item);
		continue;
	}
	set.add(item);
}
for (const item of set) {
	try {
		set.delete(item);
	} catch {
		f();
	}
	set.add(item);
}
for (const item of set) {
	try {
		set.delete(item);
	} finally {
		continue;
	}
	set.add(item);
}
for (const item of set) {
	label: {
		set.delete(item);
	}
	set.add(item);
}
for (const item of set) {
	label: {
		set.delete(item);
		break label;
	}
	set.add(item);
}
for (const item of set) {
	switch (item) {
		case 1:
			set.delete(item);
		case 2:
			break;
		default:
			f();
	}
	set.add(item);
}
for (const item of set) {
	switch (item) {
		case 1:
			set.delete(item);
		case 2:
			continue;
		default: {
			set.delete(item);
			return_();
		}
	}
	set.add(item);
}
for (const item of set) {
	switch (item) {
		case 1:
			set.delete(item);
			set.add(item);
			break;
		default:
			set.add(item);
	}
}
for (const [value] of set.entries()) {
	set.delete(value);
	set.add(value);
}
for (const value of set.values()) {
	set.delete(value);
}
for (const value of set.keys()) {
	set.delete(value);
	set.add(1);
}
for (const [key, value] of map) {
	map.delete(key);
	map.set(key, value);
	map.set('b', value);
	map.clear();
}
for (const [key, value] of map) {
	map.set(key, value + 1);
}
for (const [key, value] of map.entries()) {
	map.set(key, value);
	map.delete(key);
}
for (const entry of map) {
	map.delete(entry as unknown as string);
	map.delete(entry[0]);
}
for (const key of map.keys()) {
	map.delete(key);
	map.set(key, 1);
}
for (const value of map.values()) {
	map.delete(value as unknown as string);
}
for (const [, value] of map) map.set('ñ😀', value);
for (const {length} of map) map.delete(String(length));
for (let item of set) set.delete(item);
for (var item of set) set.delete(item);
for (mutable of [array]) mutable.push(1);
for (const item of mutable) {
	mutable = [];
	mutable.push(item);
}
for (const item of object.array) {
	object.array.push(item);
	object['array'].push(item);
	object.ñ.push(item);
	array.push(item);
}
for (const item of object['ñ']) object.ñ.push(item);
for (const item of object.set) {
	object.set.delete(item);
	object.set.add(item + 1);
}
for (const item of unknown_) {
	unknown_.push(item);
	unknown_.add(item);
	unknown_.set(item);
	unknown_.delete(item);
	unknown_.set(1, 2);
	unknown_.clear();
}
for (const [key] of unknown_) {
	unknown_.delete(key);
	unknown_.set(key, 1);
	unknown_.add(key);
}
for (const item of array) {
	for (const other of array) {
		array.push(other);
		array.push(item);
	}
}
for (const item of set) {
	for (const other of set) {
		set.add(other);
		set.add(item);
		set.delete(other);
		set.delete(item);
	}
}
for (const item of set.values()) {
	const inner = new Set<number>();
	for (const other of inner) {
		set.add(other);
		inner.add(item);
	}
}
for (const item of array) {
	const array = [1];
	array.push(item);
}
for (const item of array) {
	class Inner {
		field = array.push(item);
	}
	function inner() {
		array.push(item);
	}
	f(Inner, inner);
}
for (const item of array as readonly number[]) array.push(item);
for (const item of (array)) (array).push(item);
for (const item of object?.array) object.array.push(item);
for (const index in array) array.push(Number(index));
for (const item of f() as unknown as number[]) array.push(item);
async function asynchronous() {
	for await (const item of array) array.push(item);
	for (const item of array) array.push(await item);
}
class A {
	#items = [1];
	items = new Set([1]);
	run() {
		for (const item of this.#items) this.#items.push(item);
		for (const item of this.items) {
			this.items.add(1);
			this.items.delete(item);
		}
		for (const item of this as unknown as number[]) (this as unknown as number[]).push(item);
	}
}
function parameters(list: number[], tuple: [number, number], readonlySet: ReadonlySet<number>, generic: Array<string> | undefined) {
	for (const item of list) list.push(item);
	for (const item of tuple) tuple.push(item);
	for (const item of readonlySet) (readonlySet as Set<number>).add(item + 1);
	for (const item of generic!) generic!.push(item);
	for (const item of list) {
		if (a) return list.push(item);
	}
}
function return_() {}
// The tests of the rule that call the linter themselves.
declare const kind: number;
for (const value of set) {
	switch (kind) {
		case 0: f(0);
		case 1: f(1);
		case 2: f(2);
		case 3: f(3);
		case 4: f(4);
		case 5: f(5);
		case 6: f(6);
		case 7: f(7);
		case 8: f(8);
		case 9: f(9);
		case 10: f(10);
		case 11: f(11);
		case 12: f(12);
		case 13: f(13);
		case 14: f(14);
		case 15: f(15);
		case 16: f(16);
		case 17: f(17);
		case 18: f(18);
		case 19: f(19);
		case 20: f(20);
		case 21: f(21);
		case 22: f(22);
		case 23: f(23);
		case 24: f(24);
		case 25: f(25);
		case 26: f(26);
		case 27: f(27);
		case 28: f(28);
		case 29: f(29);
		case 30: f(30);
		case 31: f(31);
		case 32: f(32);
		case 33: f(33);
		case 34: f(34);
		case 35: f(35);
		case 36: f(36);
		case 37: f(37);
		case 38: f(38);
		case 39: f(39);
		case 40: f(40);
		case 41: f(41);
		case 42: f(42);
		case 43: f(43);
		case 44: f(44);
		case 45: f(45);
		case 46: f(46);
		case 47: f(47);
		case 48: f(48);
		case 49: f(49);
		case 50: f(50);
		case 51: f(51);
		case 52: f(52);
		case 53: f(53);
		case 54: f(54);
		case 55: f(55);
		case 56: f(56);
		case 57: f(57);
		case 58: f(58);
		case 59: f(59);
		case 60: f(60);
		case 61: f(61);
		case 62: f(62);
		case 63: f(63);
		case 64: f(64);
		case 65: f(65);
		case 66: f(66);
		case 67: f(67);
		case 68: f(68);
		case 69: f(69);
		case 70: f(70);
		case 71: f(71);
		case 72: f(72);
		case 73: f(73);
		case 74: f(74);
		case 75: f(75);
		case 76: f(76);
		case 77: f(77);
		case 78: f(78);
		case 79: f(79);
		case 80: f(80);
		case 81: f(81);
		case 82: f(82);
		case 83: f(83);
		case 84: f(84);
		case 85: f(85);
		case 86: f(86);
		case 87: f(87);
		case 88: f(88);
		case 89: f(89);
		case 90: f(90);
		case 91: f(91);
		case 92: f(92);
		case 93: f(93);
		case 94: f(94);
		case 95: f(95);
		case 96: f(96);
		case 97: f(97);
		case 98: f(98);
		case 99: f(99);
		default: set.delete(value); break;
	}
	set.add(value);
}
for (const value of set) {
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.add(value);
	set.delete(value);
	if (a) { set.add(value); }
}
function continueFinalizer() {
	let additions = 0;
	outer: for (const value of set) {
		try { set.delete(value); } finally { continue; }
		additions++;
		set.add(value);
	}
	return "done";
}
function breakFinalizer() {
	let additions = 0;
	outer: for (const value of set) {
		try { set.delete(value); } finally { break; }
		additions++;
		set.add(value);
	}
	return "done";
}
function returnFinalizer() {
	let additions = 0;
	outer: for (const value of set) {
		try { set.delete(value); } finally { return "returned"; }
		additions++;
		set.add(value);
	}
	return "done";
}
function throwFinalizer() {
	let additions = 0;
	outer: for (const value of set) {
		try { set.delete(value); } finally { throw new Error("failure"); }
		additions++;
		set.add(value);
	}
	return "done";
}
function catchDeleteFinalizer() {
	let additions = 0;
	outer: for (const value of set) {
		try { throw 1; } catch { set.delete(value); } finally { continue; }
		additions++;
		set.add(value);
	}
	return "done";
}
for (const key of map.keys()) { try { map.delete(key); } finally { continue; } f(); map.set(key, 2); }
for (const [key] of map) { try { map.delete(key); } finally { continue; } f(); map.set(key, 2); }
for (const value of set) { try { set.delete(value); } finally { f("final"); } set.add(value); f("add"); break; }
for (const value of set) { try { set.delete(value); } finally { f("final"); while (true) { break; } } set.add(value); f("add"); break; }
export {};
