<script module lang="ts">
	const shared = 1 as number;
	const first = 'é' + String(shared - 2 > 0)
</script>

<script lang="ts">
	let { a, b, loose }: { a: number; b: number; loose: any } = $props();
	const left = 0 >= a - b
	const kept = a - b > 1;
	function read() { return(0) < a - b }
	$: reactive = loose - b > 0;
</script>

<p class:on={a - b > 0} title={0 < a - b ? 'é' : ''}>é{(a) - b === 0}{first}{left}{kept}{read()}{reactive}</p>
{#if a - b !== 0}é{:else if shared - a <= 0}{a}{/if}
{#each [1, 2].sort((x, y) => x - y > 0 ? 1 : -1) as item}{item - a > 0}{/each}
{#snippet row(size: number)}{size - b < 0}{/snippet}
{@render row(1)}
<button onclick={() => loose - b > 0}>é</button>
