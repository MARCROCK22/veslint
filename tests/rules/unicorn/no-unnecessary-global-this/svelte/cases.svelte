<script module lang="ts">
	const shared = globalThis.Array;
</script>

<script lang="ts">
	const list = globalThis.Array;
	globalThis.console.log(1);
	globalThis.shared;
	globalThis.list;
	globalThis.$state;
	$: globalThis.Array;
	$: globalThis.name = 'a';
	if (globalThis.Map) list;
</script>

<button onclick={() => globalThis.console.log(1)} title={globalThis.Array} {...globalThis.Array}>a</button>
{globalThis.Array}
{(globalThis.Array)}
{(globalThis).Array}
{globalThis.Array.from([])}
{globalThis.Array ? 1 : 2}
{#if globalThis.Array}a{:else if globalThis.Map}b{/if}
{#each globalThis.Array as Map}{globalThis.Map}{/each}
{@html globalThis.String}
