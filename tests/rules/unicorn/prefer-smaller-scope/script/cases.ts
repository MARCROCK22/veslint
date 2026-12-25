// No import nor export: other files see its types.
type Shared = number;
function f() {
	type Inner = number;
	if (Math.random()) {
		return 1 as Shared | Inner;
	}
}
const top = 1;
if (Math.random()) {
	console.log(top);
}
