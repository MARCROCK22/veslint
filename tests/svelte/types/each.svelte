<script lang="ts">
	let items = [{ id: 1, list: ['a'] }];
	let size = 1;
</script>

{#each items as item, index (item.id + index)}
	{@const size = item.list.length}
	{@const { id } = item }
	{size}{id}{index}
{/each}
{#each items as { id, list: [first] } (size + id)}{@const size = id}{first}{size}{/each}
{#each items as item (((x) => x + size + item.id)(1))}{@const size = item.id}{size}{:else}{size}{/each}
{#each { length: 3 }}x{/each}
{#each { length: 3 }, i}{i}{/each}
{#each (items) as item (item)}{#each item.list as el, j (el + size)}{@const size = j}{el}{size}{/each}{/each}
{#each new Set([1, 2]) as n}{n}{/each}
{#each items /* c */ as /* d */ item /* e */ (item /* f */)}{item.id}{/each}
