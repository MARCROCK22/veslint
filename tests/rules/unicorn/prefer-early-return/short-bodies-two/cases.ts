declare const a: boolean;
declare function f(...values: unknown[]): number;
function two(value: number) {
	if (value) return;
	f(value);
	f(value);
}
function three(value: number) {
	if (value) return;
	f(value);
	f(value);
	f(value);
}
  function indented(value: number) {
    if (value ?? a) return;
    f(value);

    f({
      value,
    });
  }
