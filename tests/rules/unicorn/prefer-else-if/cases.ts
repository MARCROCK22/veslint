declare const a: boolean, b: boolean, n: number, s: string, big: bigint, u: unknown;
declare function f(...values: unknown[]): number;
declare const object: {a: string; b: {c: number}; ñ: string; flag: boolean; optional?: {a: string}};
let mutable: string = 'a';

if (s === 'a') {
	f();
}
if (s === 'b') {
	f();
}
function calls() {
	if (s === 'a') {
		n;
	}

	if (s === 'ñ😀') {
		n;
	}
	f();
	if (s === 'a') {
		n;
	}
	// comment
	if (s === 'b') {
		n;
	}
	f();
	if (s === 'a') n;
	if (s === 'b') n;
	if (s === 'c') n;
	f();
	if (s === 'a') {
		n;
	} else if (s === 'b') {
		n;
	}
	if (s === 'c') {
		n;
	} else if (s === 'd') {
		n;
	}
	f();
	if (s === 'a') {
		n;
	} else {
		f();
	}
	if (s === 'b') {
		n;
	}
	f();
	if (s === 'a') {
		n;
	}
	if (s === 'b') {
		n;
	} else {
		f();
	}
}
function exits() {
	if (s === 'a') {
		return;
	}
	if (s === 'b') {
		f();
	}
	if (s === 'a') {
		process.exit(1);
	}
	if (s === 'b') {
		throw new Error('a');
	}
	if (s === 'a') {
		if (a) return;
	}
	if (s === 'b') {
		f();
	}
}
function overlapping() {
	if (s === 'a') {
		f();
	}
	if (s === `a`) {
		f();
	}
	f();
	if (n === 1) {
		n;
	}
	if (n === 1.0) {
		n;
	}
	if (n === 0x2) {
		n;
	}
	f();
	if (u === null) n;
	if (u === undefined) n;
	if (u === '1') n;
	if (u === 1) n;
	if (u === 1n) n;
	if (u === true) n;
	if (u === 'true') n;
	if (u === null) n;
	f();
	if (big === 1n) n;
	if (big === 1_0n) n;
	if (big === 10n) n;
}
function several() {
	if (s === 'a' || s === 'b') {
		n;
	}
	if ('c' === s || s === 'd') {
		n;
	}
	f();
	if (s === 'a' || s === 'b') {
		n;
	}
	if (s === 'b' || s === 'c') {
		n;
	}
	f();
	if (s === 'a' || object.a === 'b') {
		n;
	}
	if (s === 'c') {
		n;
	}
	f();
	if (s === 'a' && a) {
		n;
	}
	if (s === 'c') {
		n;
	}
	f();
	if (s == 'a') n;
	if (s == 'b') n;
	f();
	if (s !== 'a') n;
	if (s !== 'b') n;
	f();
	if (s === s) n;
	if ('a' === 'b') n;
	if (s === 'c') n;
	if (u === /a/) n;
	if (u === 'b') n;
}
function members() {
	if (object.a === 'a') {
		n;
	}
	if (object['a'] === 'b') {
		n;
	}
	f();
	if (object.b.c === 1) f();
	if (object!.b.c === 2) f();
	f();
	if (object[`ñ`] === 'a') f();
	if (object.ñ === 'b') f();
	f();
	if (object[s as 'a'] === 'a') f();
	if (object[s as 'a'] === 'b') f();
	f();
	if (object.optional?.a === 'a') f();
	if (object.optional?.a === 'b') f();
}
function booleans() {
	if (a) {
		n;
	}
	if (!a) {
		n;
	}
	f();
	if (a) n;
	if (a) n;
	f();
	if (!!a) n;
	if (!Boolean(a)) n;
	f();
	if (Boolean(n)) n;
	if (!Boolean(n)) n;
	f();
	if (n) n;
	if (!n) n;
	f();
	if (object.flag) f();
	if (!object.flag) f();
	f();
	if (a as boolean) n;
	if (!(a as boolean)) n;
	f();
	if (a === true) n;
	if (a === false) n;
	f();
	if (a) n;
	if (a === false) n;
	f();
	if (a) n;
	if (!b) n;
}
function mutations() {
	if (mutable === 'a') {
		mutable = 'b';
	}
	if (mutable === 'b') {
		f();
	}
	f();
	if (mutable === 'a') {
		[mutable] = ['b'];
	}
	if (mutable === 'b') f();
	f();
	if (mutable === 'a') {
		f(() => { mutable = 'b'; });
	}
	if (mutable === 'b') f();
	f();
	if (object.a === 'a') object.a = 'b';
	if (object.a === 'b') f();
	f();
	if (object.b.c === 1) object.b = {c: 2};
	if (object.b.c === 2) f();
	f();
	if (object.b.c === 1) object.b.c++;
	if (object.b.c === 2) f();
	f();
	if (object.a === 'a') delete (object as any).a;
	if (object.a === 'b') f();
	f();
	if (object.a === 'a') for (object.a of ['b']);
	if (object.a === 'b') f();
	f();
	if (mutable === 'a') {
		var mutable: string = 'b';
	}
	if (mutable === 'b') f();
	f();
	if (object.a === 'a') object.b.c = 1;
	if (object.a === 'b') f();
}
function dangling() {
	if (s === 'a')
		if (a) n;
	if (s === 'b') n;
	f();
	if (s === 'a')
		while (a)
			if (b) n;
	if (s === 'b') n;
	f();
	if (s === 'a')
		if (a) n;
		else n;
	if (s === 'b') n;
	f();
	if (s === 'a')
		do if (b) n; while (a);
	if (s === 'b') n;
	f();
	if (s === 'a')
		label: for (;;) if (b) n;
	if (s === 'b') n;
}
function notNext() {
	if (s === 'a') n;
	;
	if (s === 'b') n;
	switch (n) {
		case 1:
			if (s === 'a') n;
			if (s === 'b') n;
	}
}
class A {
	#value = 'a';
	flag = false;
	static {
		if (s === 'a') n;
		if (s === 'b') n;
	}
	run() {
		if (this.#value === 'a') n;
		if (this.#value === 'b') n;
		f();
		if (this.flag) n;
		if (!this.flag) n;
	}
}
namespace N {
	if (s === 'a') n;
	if (s === 'b') n;
}
