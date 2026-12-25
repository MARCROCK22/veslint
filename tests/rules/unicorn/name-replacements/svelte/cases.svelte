<script module lang="ts">
	export const err = 1;
	const db = 2;
</script>

<script lang="ts">
	import { writable } from 'svelte/store';
	let { pwd, num: num2 = 1 }: { pwd: string; num?: number } = $props();
	const btn = 1, src = writable(1), e = 3, props = 4;
	let el = $state<HTMLElement>();
	function cb(err: number) { return err; }
	/** @param err */
	function documented(err: number) { return err; }
	console.log($src, db, props, documented);
</script>

<p title={String(btn)} onclick={() => cb(1)} bind:this={el}>{btn}{pwd}{num2}{e}</p>
{#each [1] as msg, idx (idx)}{msg}{@const val = msg}{val}{/each}
{#each [{ str: 1 }] as { str }}{str}{/each}
{#await Promise.resolve(1) then res}{res}{:catch err}{err}{/await}
{#snippet row(dir: number)}{dir}{/snippet}
{@render row(1)}
<button onclick={(e) => { const len = e; return len; }}>a</button>
