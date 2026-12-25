declare const a: number;
declare function f(...args: unknown[]): number;
export function read() {
	if (a) {
		a;
		f(2);
		if (f(3)) {
			f(4);
		}
	} else {
		a;
		f(5);
		if (f(3)) {
			f(4);
		}
	}
}
