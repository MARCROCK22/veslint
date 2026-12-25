declare const a: number;
declare const b: number;
declare const c: number;
declare function f(...args: unknown[]): void;

export function branches() {
	if (a) { f(); } else { f(); }
	if (a) f(); else f();
	if (a) f(); else { f(); }
	if (a) { f() } else { f(); }
	if (a) { f(); /* comment */ } else { f(); }
	if (a) { f(); } else if (b) { f(); } else { f(); }
	if (a) { f(); } else if (b) { f(1); } else { f(); }
	if (a) { f(1); } else if (b) { f(); } else if (c) { f(); }
	if (a) {} else {}
	if (a) { ; } else { ; }
	if (a) ; else ;
	if (a) { f();; } else { ;f(); }
	if (a) { f( 1 ) } else { f(1) }
	if (a) { f("1"); } else { f('1'); }
	if (a) { { f(); } } else { f(); }
	if (a) { { f(); } } else { { f(); } }
	if (a) { if (b) f(); else f(); } else { if (b) f(); else f(); }
	if (a) { const x = 1; f(x); } else { const x = 1; f(x); }
	if (a) { f<number>(); } else { f(); }
	if (a) { return; } else { return }
	if (a) {
		f(1);
		f(2);
	} else if (b) {
		f(1);

		f(2);
	} else
		f(3);
}
declare function g<T>(value?: T): void;
if (a) { g<number>(1); } else { g<number>(1); }
if (a) { f({ a, b }); } else if (b) { f({ a,
	b }); }
if (a) { 'use strict'; } else { 'use strict'; }
if (a) { f(a, b,); } else { f(a, b); }
if (a) { f(a as number); } else { f(a as number); }
if (a) f(); else if (b) f(); else if (c) f(); else f();
