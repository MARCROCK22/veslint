export {};
type Alias = number;
function f() {
	const a = 1;
	if (Math.random()) {
		return a as Alias;
	}
}
