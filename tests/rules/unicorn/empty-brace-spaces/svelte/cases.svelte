<script module lang="ts">
	export const first = { };
	export function run(...values: unknown[]) { }
	{ }
</script>

<script lang="ts">
	class Value { }
	let value: object = $state({ });
	let element: HTMLElement | undefined = $state();
	$effect(() => { });
	{
	}
	if (value) { } else { }
</script>

<p style={{ } as any} onclick={() => { }} {...{ }}>{run({ })}{value}{Value}</p>
{#if value}x{:else if run({ })}{{ }}{:else}{/if}
{#each [{ }] as item (item)}{@const other = { }}{other}{:else}{run({ })}{/each}
{#each [{ }] as { }}x{/each}
{#await run({ })}x{:then { }}x{:catch { }}x{/await}
{#key { }}x{/key}
{#snippet snippet({ }: { }, other = { })}{other}{/snippet}
{@render snippet({ }, { })}
{@html run({ })}
<input bind:value={() => { }, (value) => { }} use:run={{ }} />
<p bind:this={element} class={{ }} class:first={{ }} style:color={run({ }) as any}>x</p>
<style>
	p { }
</style>
