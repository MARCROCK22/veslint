type Alias = number;
function f() {
	type Inner = Alias;
	if (Math.random()) {
		return 1 as Inner;
	}
}
