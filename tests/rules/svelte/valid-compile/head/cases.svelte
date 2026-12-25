<svelte:head>
	<meta class="head" name="a" content="b" />
</svelte:head>

<ul><li class="item">x</li></ul>

<style>
	<!--
	.head { color: red; }
	-->
	li:nth-child(2N + 1 of .item) { color: red; }
	li:nth-child(odd of:not(.item)) { color: red; }
	.item::part(.missing) { color: red; }
	*|li { color: red; }
	.b:global(.on) { color: red; }
	.item:not(.other) { color: red; }
</style>
