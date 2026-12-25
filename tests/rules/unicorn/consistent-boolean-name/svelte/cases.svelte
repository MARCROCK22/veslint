<script module lang="ts">
	export const completed = true;
	const isText = 'a';
</script>

<script lang="ts">
	import { writable } from './vue';
	let { open, isLabel, shown: hidden = true }: { open: boolean; isLabel: string; shown?: boolean } = $props();
	let visible = $state(false), isVisible = $state(false), isName = $state('a');
	const active = $derived(visible && open), isTitle = $derived(isLabel), store = writable(true), isStore = writable(false);
	const used = true, unused = true;
	function toggle(on: boolean) {
		visible = on;
		isVisible = !on;
	}
	function ready() {
		return used;
	}
	class State { open = $state(true); isText = $state('a'); }
</script>

<p hidden={used} class={active ? 'a' : isTitle} onclick={() => toggle(true)}>{completed}{ready()}{$store}{$isStore}{hidden}</p>
{#each [true] as checked, isIndex (isIndex)}{checked}{@const local = checked}{@const isLocal = 'a'}{local}{isLocal}{/each}
{#each [{ a: true }] as { a: flagged }}{flagged}{/each}
{#each [['a', 1]] as [key, value]}{key}{value}{/each}
{#each [1] as isItem}{isItem}{/each}
{#await Promise.resolve(true) then loaded}{loaded}{:catch isError}{isError}{/await}
{#snippet snippet(enabled: boolean, isParam: string)}{enabled}{isParam}{/snippet}
{@render snippet(true, 'a')}
<button onclick={(event) => { const pressed = true; const isPressed = 'a'; return pressed && isPressed; }}>{isText}</button>
<button onclick={(on: boolean) => on}>{isName}</button>
<input type="checkbox" bind:checked={visible} />
