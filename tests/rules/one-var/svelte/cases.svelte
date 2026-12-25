<script module lang="ts">
	const a = 1; const b = 2, c = 3;
	export let d; let e;
	let f, g;
</script>

<script lang="ts">
	const h = 1, i = 2;
	let j; let k;
	let l, m,
		n;
	export let o, p = 1;
	function q() { let r; let s; var t, u; }
</script>

<p title={(() => { let v; let w, x; })()} onclick={() => { const y = 1; const z = 2, a = 3; }}>a</p>
{#each [1] as i}{@const o = 1}{@const p = 2}{o}{p}{(function () { var q; var r, s; })()}{/each}
{#snippet s()}{@const a = () => { let b; let c; }}{a}{/snippet}
{#if (() => { let d; let e, f; })()}a{/if}
