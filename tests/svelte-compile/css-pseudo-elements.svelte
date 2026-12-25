<p class="a">x</p>
<style>
	p::before { color: red; }
	p::highlight(name) { color: red; }
	p::part(foo bar) { color: red; }
	p::slotted(.missing) { color: red; }
	p::view-transition-old(root) { color: red; }
	.b::before { color: red; }
	::selection { color: red; }
	.a::slotted(span)::before { color: red; }
	:global(::view-transition-group(*)) { color: red; }
</style>
