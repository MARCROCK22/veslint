<script module lang="ts">
	const limit = 1 as number;
</script>

<script lang="ts">
	let { a, b }: { a: number; b: number } = $props();
	const same = a === b && a === limit && b === limit
</script>

<p title={a === b && a === 1 && b === 1 ? 'é' : ''}>{same}{a > 0 && b > 1 && a === b}</p>
{#if a === limit && a !== b && b !== limit}é{/if}
