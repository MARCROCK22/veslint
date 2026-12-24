<script lang="ts">
	let action: { name: string; id: number } | null = $state(null);
	let items = [1, 2];
</script>

{#if action?.name === 'change'}
	{const value = $derived(action.id)}
	{let count: number = $state(0)}
	{let a = 1, b = a }
	{const { name, ...others } = action}
	{value}{count}{a}{b}{name}{others}
{/if}
{#each items as item}
	{const double = item * 2 /* twice */}
	{let text = ';' }
	{double}{text}
{/each}
{#snippet row(x: number)}{const y = $derived(x + 1)}{y}{/snippet}
{@render row(1)}
