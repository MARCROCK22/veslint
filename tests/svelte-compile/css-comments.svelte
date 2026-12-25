<p class="a b">x</p>
<style>
	/* a */
	.a/* b */.b { color: red; }
	.a /* c */ .c { color: red; }
	/* d */ .d /* e */, /* f */ .e { color: red; }
	.a { /* g */ color /* h */: /* i */ red /* j */; /* k */ }
	.a { color: red; /* unclosed-looking * / */ }
	@media /* l */ print /* m */ { /* n */ .f { color: red; } /* o */ }
	/* p */
</style>
