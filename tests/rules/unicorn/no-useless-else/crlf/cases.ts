declare const a: boolean;
declare function f(...values: unknown[]): number;
function crlf() {
	if (a) {
		return 1;
	} else {
		f();
		// 😀 ñ
		f(1);
	}
}
function crlfNoBlock() {
  if (a) return 1;
  else f();
}
