<script lang="ts">
	const { items, pairs }: { items: { id: number; name: string }[]; pairs: [string, number][] } = $props();
	const total = items.length;
	let chosen = $state<number[]>([]);
	let last = $state(0);
	const unit = 'px';
</script>

{#each items as item,index ( item.id )}
	<p>{index} {item.name}</p>
	<input type="checkbox" bind:group={chosen} value={item.id} onchange={() => (last = item.id)} />
{/each}
{#each pairs as [name ,count] (name)}
	<p>{name} {count}</p>
{/each}
{#snippet row( label: string,size: number )}
	{@const doubled = size * 2 }
	<b>{label} {doubled}</b>
{/snippet}
{@render row( 'total',total )}{last}{`${unit}`}
