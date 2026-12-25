<ul><li class="a">x</li><li>y</li></ul>
<style>
	li:nth-child(2n+1) { color: red; }
	li:nth-child(2N + 1) { color: red; }
	li:nth-child( -n+3 ) { color: red; }
	li:nth-child(+n) { color: red; }
	li:nth-child(+3) { color: red; }
	li:nth-child(n) { color: red; }
	li:nth-child(EVEN) { color: red; }
	li:nth-child(even) { color: red; }
	li:nth-child(odd of .a) { color: red; }
	li:nth-child(2n of .a, .b) { color: red; }
	li:nth-child(2n+1 of:not(.a)) { color: red; }
	li:nth-child(3 of li) { color: red; }
	li:nth-last-child(2n - 1) { color: red; }
	.b:nth-child(2n+1) { color: red; }
</style>
