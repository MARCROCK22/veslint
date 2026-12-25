<script module lang="ts">
	const shared = 'é' as string;
	const first = shared && shared
</script>

<script lang="ts">
	let { a, b, list }: { a: string; b: string; list: { name: string }[] } = $props();
	const nested = a && b && a;
	function read() { return(a)||a }
	$: reactive = a ?? a;
</script>

<p class:on={a && a} title={a || (b || b)}>é{(a) && a}{first}{nested}{read()}{reactive}</p>
{#if a && b && b}é{:else if shared || shared}{a}{/if}
{#each list || list as item}{item.name && item.name}{/each}
{#snippet row(name: string)}{name || name}{/snippet}
{@render row(a && a)}
<button onclick={() => a && a}>é</button>
