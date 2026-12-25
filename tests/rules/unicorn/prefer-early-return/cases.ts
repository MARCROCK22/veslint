declare const a: boolean, n: number, u: unknown;
declare function f(...values: unknown[]): number;

function declaration(value: number) {
	if (value) {
		f(value);
		f('ñ😀');
	}
}
const expression = function (value: number) {
	f(value);
	if (!value) {
		f(value);
		f(value);
	}
};
const arrow = (value: number) => {
	if (value > n) {
		f(value);
		f(value);
	}
};
const concise = (value: number) => f(value);
class A {
	constructor(value: number) {
		if (value <= n) {
			f(value);
			f(value);
		}
	}
	method(value: number) {
		if ((value as number) >= n) {
			f(value);
			f(value);
		}
	}
	get value() {
		if (a) {
			f();
			f();
		}
		return 1;
	}
	set value(value: number) {
		if (value) {
			f();
			f();
		}
	}
	static {
		if (a) {
			f();
			f();
		}
	}
	abstractLike?(value: number): void;
}
declare function ambient(value: number): void;
function overload(value: number): void;
function overload(value: string): void;
function overload(value: unknown) {
	if (value !== u) {
		f(value);
		f(value);
	}
}
function one(value: number) {
	if (value) {
		f(value);
	}
}
function withElse(value: number) {
	if (value) {
		f(value);
		f(value);
	} else {
		f();
	}
}
function returns(value: number) {
	if (value) {
		f(value);
		return 1;
	}
}
function parameter(value: number) {
	if (a) {
		const value = 1;
		f(value);
	}
}
function lexical(value: number) {
	if (value) {
		const other = f(value);
		f(other);
	}
}
function lexicalNotAlone(value: number) {
	f(value);
	if (value) {
		const other = f(value);
		f(other);
	}
}
function lexicalInTest(value: number) {
	if (f(n)) {
		const n = 1;
		f(n);
	}
}
function lexicalNamedArguments() {
	if (a) {
		let arguments_ = 1, [b, {c}] = [1, {c: 2}];
		f(arguments_, b, c);
	}
}
function lexicalType(value: number) {
	if (value) {
		type value = number;
		f();
		f();
	}
}
function lexicalInterface(value: number) {
	if (value) {
		interface I { a: number }
		f({} as I);
	}
}
function lexicalEnum(value: number) {
	if (value) {
		enum E { A }
		f(E.A);
	}
}
function lexicalFunction(value: number) {
	if (value) {
		function inner() {}
		inner();
	}
}
function lexicalUsing(value: number) {
	if (value) {
		using resource = {[Symbol.dispose]() {}};
		f(resource);
	}
}
function directEval(value: number) {
	if (eval('value')) {
		const other = f(value);
		f(other);
	}
}
function indirectEval(value: number) {
	if ((0, eval)('value')) {
		const other = f(value);
		f(other);
	}
}
function template(value: number) {
	if (value) {
		f(`a
b`);
		f();
	}
}
function commentAfter(value: number) {
	if (value) {
		f();
		f();
	} // after
}
function commentAfterLine(value: number) {
	if (value < n) {
		f();
		f();
	}
	// after
}
function commentInside(value: number) {
	if (value) /* c */ {
		f();
		f();
	}
}
function commentInTest(value: number) {
	if (/* before */ value /* after */) {
		f();
		f();
	}
}
function commentInTestLine(value: number) {
	if (value // after
	) {
		f();
		f();
	}
}
function commentAfterNot(value: number) {
	if (! /* c */ value) {
		f();
		f();
	}
}
function commentInBody(value: number) {
	if (value) {
		// first
		f(); // second

		/* third */
		f();
		// last
	}
}
function lineCommentSameLine(value: number) { if (value) {
	f();
	f(); // line
}}
function oneLine(value: number) { if (value) { f(); f(); } }
function conditions(b: boolean, c: boolean) {
	const first = () => { if (b && c) { f(); f(); } };
	const second = () => { if (b || c) { f(); f(); } };
	const third = () => { if (b ?? c) { f(); f(); } };
	const fourth = () => { if (b === c) { f(); f(); } };
	const fifth = () => { if (b != c) { f(); f(); } };
	const sixth = () => { if (b ? c : b) { f(); f(); } };
	const seventh = () => { if (b as boolean) { f(); f(); } };
	const eighth = () => { if (b!) { f(); f(); } };
	const ninth = () => { if (!(b as boolean)) { f(); f(); } };
	const tenth = () => { if ((b, c)) { f(); f(); } };
	const eleventh = () => { if (!!b) { f(); f(); } };
	const twelfth = () => { if (typeof b === 'string') { f(); f(); } };
	const thirteenth = () => { if (u instanceof Error) { f(); f(); } };
	const fourteenth = () => { if ('a' in {a: 1}) { f(); f(); } };
	const fifteenth = () => { if (b satisfies boolean) { f(); f(); } };
	const sixteenth = async () => { if (await b) { f(); f(); } };
	const seventeenth = function * () { if (yield b) { f(); f(); } };
	const eighteenth = () => { if ((n > 1) === true) { f(); f(); } };
	const nineteenth = () => { let x; if (x = b) { f(); f(); } };
	const twentieth = () => { if ((<number>n) < 1) { f(); f(); } };
}
function spaces(value: number) {
  if (value) {
    f();

    if (a) {
      f();
    }
  }
}
function noBlock(value: number) {
	if (value) if (a) { f(); f(); }
}
namespace N {
	if (a) {
		f();
		f();
	}
}
if (a) {
	f();
	f();
}
