<p class="a">x</p>
<p id="b" class="b">é 😀</p>

<style lang="scss">
	<!-- // .z { }
	.a { color: red; } -->
	.a, // one .c
	.b { color: red; }
	.a // two
	{ color: red; }
	.a /* three */ , // four 😀
	/* five */ #b { color: red; .b/* six */ { color: red; } }
	.a { background: url(http://example.com/a.png); .b { color: red; } }
	p { // seven
		&.a, /* eight */ .b { color: red; }
	}
</style>
