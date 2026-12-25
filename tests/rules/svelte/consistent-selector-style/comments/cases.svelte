<p class="a">x</p>
<p id="b" class="b">é 😀</p>
<i class="c"></i>
<i class="d"></i>

<style>
	<!-- .a { color: red; } -->
	/* 😀 */ .a/* one */ { color: red; }
	.a /* two */ , /* three */ #b { color: red; }
	p/* four */ > /* five */ .b { color: red; }
	.a, /* six
	seven */ .b { color: red; }
	.a,
	/* eight */
	.b /* nine */
	{ color: red; }
	.a/* ten */.b { color: red; }
	.a:not(/* eleven */ .b) { color: red; }
	.a, /* 😀 é */ #b, .b { color: red; }
	@media (min-width: 1px) { /* twelve */ .a /* thirteen */ p { color: red; } }
	--> .a { color: red; } <!--
	i.c /* fourteen */ , i { color: red; }
	.a { content: "<!-- .x { }"; }
	/* fifteen */
</style>
