<script lang="ts">
	const { items, pairs }: { items: { id: number; name: string }[]; pairs: [string, number][] } = $props();
	const total = items.length;
</script>

{#each items as item,index ( item.id )}
	<p>{index} {item.name}</p>
{/each}
{#each pairs as [name ,count] (name)}
	<p>{name} {count}</p>
{/each}
{#snippet row( label: string,size: number )}
	{@const doubled = size * 2 }
	<b>{label} {doubled}</b>
{/snippet}
{@render row( 'total',total )}
