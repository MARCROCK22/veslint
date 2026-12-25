<p class="a">x</p>
<style>
	:global(.x) { color: red; }
	:global(.x) .a { color: red; }
	:global(.x) .b { color: red; }
	:global { .y { color: red; } }
	:global .z { color: red; }
	.a :global { .y { color: red; } }
	.b :global { .y { color: red; } }
	.a:global(.on) { color: red; }
	.b:global(.on) { color: red; }
	:global(.x):is(.b) { color: red; }
	:global(.x) :is(.b, .a) { color: red; }
	:root { color: red; }
	:root .b { color: red; }
	:host { color: red; }
	:not(.b) { color: red; }
	:export { a: b; }
	:is(:global(.x)) { color: red; }
	:where(:global(.x), .b) { color: red; }
	@keyframes k { from { color: red; } to { color: blue; } }
	@keyframes -global-k { from { color: red; } 50.5% { color: blue; } }
	@media print { :global(.x) { color: red; } .c { color: red; } }
	.a { &.b { color: red; } & :global(.x) { color: red; } > .c { color: red; } .d & { color: red; } }
	:global(.x) { .c { color: red; } & { color: red; } }
</style>
