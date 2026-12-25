declare const a: number;
declare const b: number;
declare const object: { x: number };
declare function f(...args: unknown[]): number;
declare function g(...args: unknown[]): number;
let state = 0;

export function start() {
	if (a) {
		f(1);
		f(2);
	} else {
		f(1);
		f(3);
	}
	if (a) {
		a;
		f(2);
	} else {
		a;
		f(3);
	}
	if (f()) {
		a;
		f(2);
	} else {
		a;
		f(3);
	}
	if (String.raw`x`) {
		a;
		f(2);
	} else {
		a;
		f(3);
	}
	if (a) {
		b
		object.x
		f(2);
	} else if (b) {
		b
		object.x
		f(3);
	} else {
		b;
		object.x;
		f(4);
	}
}
export function end() {
	if (a) {
		f(2);
		f(1);
	} else {
		f(3);
		f(1);
	}
	if (a) {
		f(2);
		f(1);
		return 1;
	} else if (b) {
		f(3);
		f(1);
		return 1;
	} else {
		f(4);
		f(1);
		return 1
	}
	return 2;
}
export function both() {
	if (a) {
		f(0);
		f(2);
		f(1);
	} else {
		f(0);
		f(3);
		f(1);
	}
}
export function kept() {
	if (a) { f(1); } else { f(1); }
	if (a) { f(1); } else { f(1); f(2); }
	if (a) { f(1); f(2); } else if (b) { f(1); f(3); }
	if (a) f(1); else { f(1); f(2); }
	if (a) { ; f(1); } else { ; f(2); }
	if (a) { f(1); f(2); } else { f(3); f(4); }
}
export function comments() {
	if (a) {
		// first
		f(1);
		f(2);
	} else {
		f(1);
		f(3);
	}
	// before
	if (a) {
		f(1);
		f(2);
	} else {
		f(1);
		f(3);
	}
	if (a) {
		f(1); // gap
		f(2);
	} else {
		f(1);
		f(3);
	}
	if (a) {
		f(1);
		f(2); // keep
	} else {
		f(1);
		f(3);
	}
	if (a) {
		f(2);
		f(1); // lost
	} else {
		f(3);
		f(1);
	}
	if (a) {
		f(2);
		f(1);
	} else {
		f(3);
		f(1);
	} // after
	if (a) {
		f(2);
		f(1);
	} else {
		f(3);
		f(1);
	}
	// next line
	if (a) {
		// keep
		f(2);
		f(1);
	} else {
		f(3);
		f(1);
	}
}
export function declarations() {
	if (a) {
		const x = 1;
		f(x);
	} else {
		const x = 1;
		g(x);
	}
	if (a) {
		var y = 1;
		f(y);
	} else {
		var y = 1;
		g(y);
	}
	if (a) {
		const x = 1;
		f(x);
	} else {
		const x = 2;
		f(x);
	}
	if (a) {
		const z = 1;
		g(z);
		f(1);
	} else {
		g(2);
		f(1);
	}
	if (a) {
		using resource = { [Symbol.dispose]() {} };
		f(1);
	} else {
		g(2);
		f(1);
	}
	if (a) {
		f(() => later);
		const later = 1;
	} else {
		f(() => later);
		const later = 2;
	}
	if (a) {
		{ const x = 1; f(x); }
		f(2);
	} else {
		{ const x = 1; f(x); }
		f(3);
	}
	if (a) {
		function inner() {}
		inner();
		f(1);
	} else {
		g(1);
		f(1);
	}
	if (a) {
		function inner() {}
		inner();
	} else {
		g(1);
		inner();
	}
	function inner() {}
}
export function multiline() {
	if (a) {
		f(`
			x`);
		f(2);
	} else {
		f(`
			x`);
		f(3);
	}
	if (a) {
		f({
			a,
			b: () => {
				g();
			},
		});
		f(2);
	} else {
		f({
			a,
			b: () => {
				g();
			},
		});
		f(3);
	}
	if (a) {
		f(2);
		if (b) {
			g();
		}
	} else {
		f(3);
		if (b) {
			g();
		}
	}
}
export function oneLine() {
	if (a) { f(1); f(2); } else { f(1); f(3); }
	if (a) { f(2); f(1); } else { f(3); f(1); }
	if (a) { f(2); f(1) } else { f(3); f(1) }
	(b as unknown as () => void)();
	if (a) { f(2); f(1) } else { f(3); f(1) } [1].at(0);
}
export function semicolons() {
	state++
	if (a) { (b as unknown); f(2); } else { (b as unknown); f(3); }
	state++
	if (a) { [b]; f(2); } else { [b]; f(3); }
}
export function lists(x: number) {
	switch (x) {
		case 1:
			if (a) { f(1); f(2); } else { f(1); f(3); }
			break;
		default: {
			if (a) { f(2); f(1); } else { f(3); f(1); }
		}
	}
	if (b) if (a) { f(1); f(2); } else { f(1); f(3); }
	while (b) if (a) { f(2); f(1); } else { f(3); f(1); }
	label: if (a) { f(2); f(1); } else { f(3); f(1); }
	if (a) { f(1); if (b) { f(4); f(2); } else { f(4); f(3); } } else { f(1); f(2); }
}
export class Static {
	static {
		if (a) { f(2); f(1); } else { f(3); f(1); }
	}
}
if (a) {
	b;
	state++;
	f(1);
} else {
	b;
	state--;
	f(1);
}
