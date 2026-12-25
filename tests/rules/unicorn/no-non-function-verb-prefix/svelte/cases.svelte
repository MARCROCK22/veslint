<script module lang="ts">
	export const getModule = 1;
</script>

<script lang="ts">
	import { writable } from 'svelte/store';
	let { getProp, a: getA = 1, getC }: { getProp: string; a?: number; getC: () => void } = $props();
	const getName = 'a', getFunction = () => 1, getStore = writable(1);
	let getState = $state(1);
	function run(getX: number, getY: () => void) {}
	class A { getX = 1; getY = $state(1); }
</script>

<p title={getName} onclick={() => run(getState, getFunction)}>{getName}{getProp}{getA}{$getStore}</p>
{#each [1] as getItem, getIndex (getIndex)}{getItem}{@const getConst = getItem}{getConst}{/each}
{#each [{ a: 1 }] as { a: getX }}{getX}{/each}
{#await Promise.resolve(1) then getValue}{getValue}{:catch getError}{getError}{/await}
{#snippet getSnippet(getParam: number)}{getParam}{/snippet}
{@render getSnippet(1)}
<button onclick={(getEvent) => { const getLocal = 1; return getLocal; }}>a</button>
<button onclick={(getEvent: string) => 1}>b</button>
