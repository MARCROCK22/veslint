<!-- svelte-ignore options_deprecated_immutable -->
<svelte:options accessors immutable />

<script lang="ts">
	import Child from '../Child.svelte';
	let shown = false;
	let hidden = 1;
	const child = new Child({ target: document.body });
	function toggle(): void {
		shown = !shown;
		hidden += 1;
	}
</script>

{#if $$slots.default && shown}<slot />{/if}
<slot name="b" {child} />
<button onclick={toggle}>x</button>
{#each [1, 2] as item}
	<input type="number" bind:value={item} />
{/each}
