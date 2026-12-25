<script lang="ts" generics="T_a extends { key_name: string }, U, const V_b = T_a['key_name']">
	let { rows, pick_one }: { rows: T_a[]; pick_one: (row_item: T_a) => U } = $props();
	let selected_row: T_a | undefined = $state();
	type W_c = V_b;
</script>

{#each rows as row_item (row_item.key_name)}
	<button on:click={() => (selected_row = row_item)}>{pick_one(row_item)}</button>
{/each}
