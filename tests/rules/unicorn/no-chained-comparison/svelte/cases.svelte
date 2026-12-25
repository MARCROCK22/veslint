<script module lang="ts">
	const shared = 1 as number;
	const first = 'é' && 0 < shared < 5
</script>

<script lang="ts">
	let { a, b, flag }: { a: number; b: number; flag: boolean } = $props();
	const equality = a === b === true
	const kept = (a < b) === flag;
	$: reactive = a < b < shared;
</script>

<p class:on={0 < a < 5} title={a === b === flag ? 'é' : ''}>é{a < (b) < shared}{first}{equality}{kept}{reactive}</p>
{#if a < b < shared}é{:else if a === b === (shared === 1)}{a}{/if}
{#each [a < b < 1] as item}{item === flag === true}{/each}
<button onclick={() => a < b < shared}>é</button>
