<script lang="ts">
	let { call }: { call: (value: unknown) => unknown } = $props();
</script>

{#each null as item}{item}{/each}
{#await null then done}{done}{/await}
{#snippet row(cell: unknown = null)}{cell}{/snippet}
{@render row(null)}
<button onclick={null} use:call={null}>{call(null)}{call([null])}</button>
