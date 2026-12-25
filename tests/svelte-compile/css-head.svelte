<svelte:head>
	<title>x</title>
	<meta class="m" name="a" content="b" />
	<link class="l" rel="x" href="a" />
</svelte:head>
<p class="a">x</p>
<style>
	.m { color: red; }
	meta { color: red; }
	.a { color: red; }
	.l + .a { color: red; }
	title { color: red; }
	* { color: red; }
</style>
