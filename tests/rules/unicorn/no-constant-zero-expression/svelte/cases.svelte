<script module lang="ts">
	const five = 5;
	const first = 'é' + String(five * 0)
</script>

<script lang="ts">
	let { a }: { a: number } = $props();
	const times = a * 0
	function read() { return(5)*0 }
	$: reactive = 5 & 0;
</script>

<p class:on={5 * 0} title={String(0 / five)}>é{(five) * 0}{first}{times}{read()}{reactive}</p>
{#if a * 0}é{:else if 0 / 5}{a}{/if}
{#each [five * 0] as item}{item * 0}{/each}
{#snippet row(size: number)}{0 * size}{0 * 7}{/snippet}
{@render row(5 * 0)}
<button onclick={() => 5 * 0}>é</button>
