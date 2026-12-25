declare const a: number;
declare const b: number;
declare const value: { x: number };
declare function read(input?: unknown): number;

export function f1() { if (a) { return true; } else { return false; } }
export function f2() { if (a) { return false; } else { return true; } }
export function f3() { if (a) return true; return false; }
export function f4() { if (a) return false; return true; }
export function f5() { if (a > b) { return true; } return false; }
export function f6() { if (a > b) { return false; } return true; }
export function f7() { if (!a) { return true; } return false; }
export function f8() { if (!a) { return false; } return true; }
export function f9() { if (a > 1 && b < 1) { return true; } return false; }
export function f10() { if (a > 1 || b) { return true; } return false; }
export function f11() { if (a > 1 || b) { return false; } return true; }
export function f12() { if (Boolean(a)) return true; return false; }
export function f13() { if (Array.isArray(a)) return true; return false; }
export function f14() { if (Array?.isArray(a)) return true; return false; }
export function f15() { if ('x' in value) return true; return false; }
export function f16() { if (value instanceof Object) return true; else return false; }
export function f17() { if (a, b) return true; return false; }
export function f18() { if ((a, b)) return true; return false; }
export function f19() { if ((a)) return true; return false; }
export function f20() { if ((a > b)) return true; return false; }
export function f21() { if (a ? b : 1) return true; return false; }
export function f22() { if (a) return true; return true; }
export function f23() { if (a) return true as boolean; return false!; }
export function f24() { if (a) return true satisfies boolean; else { return (false); } }
export function f25() { if (a) { { return true; } } else { ; return false; ; } }
export function f26() { if (a) { read(); return true; } return false; }
export function f27() { if (a) return; return false; }
export function f28() { if (a) return true; read(); return false; }
export function f29() { if (a) return true; if (b) return true; return false; }
export function f30() { if (a) return false; if (b) return true; return false; }
export function f31() { if (a) { return true; } else {} if (b) return true; return false; }
export function f32() { if (a) return true; else if (b) return true; else return false; }
export function f33() { if (a) return true; else if (b) return true; return false; }
export function f34() { if (read(/* keep */)) { return true; } return false; }
export function f35() { if (read(/* keep */)) { return false; } return true; }
export function f36() { if (read(/* keep */) > 0) { return true; } else { return false; } }
export function f37() { if (a) { /* lost */ return true; } return false; }
export function f38() { if (a) { return true; } /* lost */ return false; }
export function f39() { if (a) { return true; } return false; /* trailing */ }
export function f40() { if (a) { return true; } return false; // trailing
}
export function f41() { if (a) { return true; } return false;
	// next line
}
export function f42() { if (/* lost */ a) return true; return false; }
export function f43() { if ((/* keep */ a)) return true; return false; }
export function f44() { const Boolean = 1; if (a) return true; return Boolean ? false : false; }
export function f45() { const Boolean = 1; if (a) return true; return false; }
export function f46() { const Boolean = 1; if (a) return false; return true; }
export function f47() { const Boolean = 1; if (a > 1) return true; return false; }
export function f48(Boolean: (x: unknown) => string) { if (Boolean(a)) return true; else return false; }
export function f49() { if (delete (value as { x?: number }).x) return true; return false; }
export function f50() { if (true) return true; return false; }
export function f51() { if (a ?? b) return true; return false; }
export function f52() { if (a > 1 && Array.isArray(b)) return true; return false; }
export function f53() { if (a as unknown as boolean) return true; return false; }
export function f54() { if (a as unknown as boolean) return false; return true; }
export async function f55() { if (await read()) return false; return true; }
export function f56(x: number) { switch (x) { case 1: if (a) return true; return false; default: if (b) return false; return true; } }
export function f57() {
	if (a) {
		return true
	}
	return false
}
export function f58() { if (a) return false; if (b) return false; return true; }
export function f59() { if (a) return false; if (b) return false; else return true; }
export const arrow = () => { if (() => 1) return true; return false; };
export const assigned = (x: number) => { if (x = 1) return false; return true; };
