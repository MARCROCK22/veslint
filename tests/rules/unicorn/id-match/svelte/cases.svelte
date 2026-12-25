<script module lang="ts">
	export const some_module = 1;
</script>

<script lang="ts">
	let { some_prop, some_two: some_three = 1 }: { some_prop: string; some_two?: number } = $props();
	const some_name = 1, some_object: any = { some_key: 1 };
	function some_function(some_param: number) { return some_param; }
	let some_element = $state();
</script>

<p title={String(some_name)} onclick={() => some_function(1)} bind:this={some_element}>{some_name}{some_prop}{some_three}{some_object.some_key}</p>
{#each [1] as some_item, some_index (some_index)}{some_item}{@const some_const = some_item}{some_const}{/each}
{#each [{ some_a: 1 }] as { some_a }}{some_a}{/each}
{#await Promise.resolve(1) then some_value}{some_value}{:catch some_error}{some_error}{/await}
{#snippet some_snippet(some_param: number)}{some_param}{/snippet}
{@render some_snippet(1)}
{#if some_name}{@html some_object.some_html}{/if}
<button onclick={(some_event) => { const some_local = some_event; return some_local; }}>a</button>
