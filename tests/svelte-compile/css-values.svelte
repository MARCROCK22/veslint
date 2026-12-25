<p class="a">x</p>
<style>
	.a { background: url(data:image/png;base64,a{b}); color: red; }
	.a { background: URL(a;b{c}); color: red; }
	.a { background: Url( "a;b" ); color: red; }
	.a { content: "a\"}b"; color: red; }
	.a { content: 'a;}'; --x: { a: b }; }
	.a { --y:; --z: ; color: red }
	.a { width: calc((1px + 2px) * 3); }
	.b { background: url(x) }
	@import url(foo.css);
	@charset "utf-8";
	@layer a, b;
	@layer a { .c { color: red; } }
	@supports (display: grid) and (not (display: inline-grid)) { .d { color: red; } }
	@container name (min-width: 1px) { .e { color: red; } }
	@font-face { font-family: x; src: url(x.woff2) format("woff2"); }
	@page :first { margin: 1in; }
	@property --p { syntax: '<color>'; inherits: false; initial-value: red; }
</style>
