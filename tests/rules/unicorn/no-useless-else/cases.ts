declare const a: boolean, b: boolean, c: boolean;
declare function f(...values: unknown[]): number;
declare const list: number[];

function returns(value: number) {
	if (value) {
		return 1;
	} else {
		return 2;
	}
}
function chained(value: number) {
	if (a) {
		return 1;
	} else if (b) {
		return 2;
	} else {
		f();
	}
	f();
}
function throws() {
	if (a) throw new Error('ñ');
	else f('😀');
}
function noSemicolon() {
	if (a) return
	else [1, 2].map(value => value)
}
function noSemicolonSafe() {
	if (a) return 1
	else f()
	return 2
}
function noSemicolonNext() {
	if (a) return 1
	else f()
	;[1].map(value => value)
}
function noSemicolonNextHazard() {
	if (a) return 1; else { f() }
	(f as () => void)();
}
function sameLine() {
	if (a) { return 1; } else { f(); } f();
}
function sameLineComment() {
	if (a) {
		return 1;
	} else {
		f();
	} // after
}
function comments() {
	if (a) {
		return 1;
	} /* before the else */ else {
		f();
	}
}
function commentsInside() {
	if (a) {
		return 1;
	} else {
		// first
		f(); // second
		/* third
		   continues */
		f();
	}
}
function commentAfterElse() {
	if (a) {
		return 1;
	} else /* c */ {
		f();
	}
}
function blockScoped() {
	if (a) {
		return 1;
	} else {
		const value = f();
		f(value);
	}
}
function blockScopedVar() {
	if (a) {
		return 1;
	} else {
		var value = f();
		f(value);
	}
}
function blockScopedType() {
	if (a) {
		return 1;
	} else {
		type T = number;
		f(0 as T);
	}
}
function blockScopedInterface() {
	if (a) {
		return 1;
	} else {
		interface T { a: number }
		f({a: 1} satisfies T);
	}
}
function blockScopedEnum() {
	if (a) {
		return 1;
	} else {
		enum E { A }
		f(E.A);
	}
}
function template() {
	if (a) {
		return 1;
	} else {
		f(`a
	b`);
	}
}
function empty() {
	if (a) {
		return 1;
	} else {
	}
	f();
}
function emptyStatement() {
	if (a) {
		return 1;
	} else;
	f();
}
function oneLine() {
	if (a) { return 1; } else { f(); }
}
function nested() {
	if (a) {
		if (b) {
			return 1;
		} else {
			throw new Error('a');
		}
	} else {
		f();
	}
}
function tries() {
	if (a) {
		try {
			return f();
		} catch {
			return 2;
		}
	} else {
		f();
	}
	if (b) {
		try {
			f();
		} finally {
			return 3;
		}
	} else {
		f();
	}
	if (c) {
		try {
			return f();
		} catch {
			f();
		}
	} else {
		f();
	}
}
function switches(value: number) {
	if (a) {
		switch (value) {
			case 1:
				return 1;
			default:
				throw new Error('a');
		}
	} else {
		f();
	}
	switch (value) {
		case 1:
			if (a) {
				return 1;
			} else {
				f();
			}
			break;
		case 2:
			if (a) {
				break;
			} else {
				f();
			}
		default:
			if (a) break;
			else f();
	}
}
function loops() {
	for (const item of list) {
		if (item) {
			continue;
		} else {
			f(item);
		}
	}
	while (a) {
		if (b) break;
		else f();
	}
	outer: for (const item of list) {
		for (;;) {
			if (item) {
				continue outer;
			} else {
				break outer;
			}
		}
	}
	for (const item of list) if (item) continue; else f(item);
}
function infinite() {
	if (a) {
		while (true) {
			f();
		}
	} else {
		f();
	}
	if (b) {
		for (;;) {
			if (c) return 1;
		}
	} else {
		f();
	}
}
function notDirect() {
	if (a)
		if (b) return 1;
		else f();
	label: if (a) return 1; else f();
	if (a) f(); else return 1;
}
function exits() {
	if (a) {
		process.exit(1);
	} else {
		f();
	}
	if (a) {
		process.exit();
		f();
	} else {
		f();
	}
	if (a) {
		(process as any).exit(1);
	} else {
		f();
	}
	if (a) {
		process?.exit(1);
	} else {
		f();
	}
	if (a) {
		f(process.exit(1));
	} else {
		f();
	}
}
function shadowed(process: {exit(): void}) {
	if (a) {
		process.exit();
	} else {
		f();
	}
}
class A {
	static {
		if (a) {
			throw new Error('a');
		} else {
			f();
		}
	}
	get value() {
		if (a) {
			return 1;
		} else {
			return 2;
		}
	}
}
namespace N {
	if (a) {
		throw new Error('a');
	} else {
		f();
	}
}
if (a) {
	throw new Error('a');
} else {
	f();
}
if (a) process.exit(1); else f();
