<script module lang="ts">
	import { writable } from 'svelte/store';
	const shared: any = writable(1);
	missing?.a;
	instance?.a;
</script>

<script lang="ts">
	const instance: any = 1;
	missing.a?.b;
	shared?.a;
	$shared?.a;
	$missing?.a;
	$state?.(1);
	$props?.();
	$$props?.a;
	$$slots?.a;
	$$restProps?.a;
	$: reactive = 1;
	reactive?.a;
	$: missing2?.a;
</script>

<button onclick={() => missing?.a} title={missing?.b} bind:this={instance}>a</button>
{missing?.a}
{instance?.a}
{$shared?.a}
{#each [1] as item, index (item?.a)}{item?.a}{index?.a}{key?.a}{/each}
{#await missing?.a then value}{value?.a}{:catch error}{error?.a}{/await}
{#snippet row(cell)}{cell?.a}{/snippet}
{@render row?.(missing?.a)}
{value?.a}
