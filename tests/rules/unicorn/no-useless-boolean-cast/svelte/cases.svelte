<script module lang="ts">
	export const rows = ['é'].filter((row) => !!row);
</script>

<script lang="ts">
	let { items }: { items: { name: string; label?: string }[] } = $props();
	const some = items.some((item) => Boolean(item.name));
	const none = items.some((item) => !!item.label);
	const documented = items.some(/** @returns {boolean} */ (item) => !!item.name);
</script>

{#if items.some((item) => !!item.name)}é{rows}{/if}
{#each items.filter((item) => Boolean(item.name)) as item}{items.some((other) => { return !!(other === item); })}{/each}
<p class:on={items.every((item) => !!item.name)}>{some}{none}{documented}</p>
