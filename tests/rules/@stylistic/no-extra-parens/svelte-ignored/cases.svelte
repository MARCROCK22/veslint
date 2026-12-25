<script lang="ts">
	let a = (1);
	let b = (a + 1);
	(a++);
	function f(): number {
		let inner = (a);
		return (inner);
	}
</script>

<p title={(a + b)}>{(a + b)}</p>
<p>{f((a))}</p>
{#if (a > b)}<b>one</b>{/if}
{#if (a)}<b>two</b>{/if}
{#each ([a, b]) as item}{(item)}{/each}
<button on:click={() => (a = (b))}>{@html (String(a))}</button>
