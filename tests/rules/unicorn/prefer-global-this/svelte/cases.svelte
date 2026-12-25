<script module lang="ts">
	window.foo;
	const shared = { window };
</script>

<script lang="ts">
	const width = window.innerWidth;
	self.foo;
	typeof window;
	$: window.bar = width;
	window.addEventListener('click', () => {});
	window.addEventListener('load', () => {});
</script>

<svelte:window onclick={() => window.foo()} />
<button onclick={() => window.close()} title={window.foo} {...window}>a</button>
{window}
{self.foo}
{typeof window}
{'foo' in window}
{#if window.foo}{global}{/if}
{#each [1] as window}{window}{/each}
