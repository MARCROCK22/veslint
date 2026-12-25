<script module lang="ts">
	export const m = { b: 1, a: 2 };
</script>

<script lang="ts">
	let { d, c }: any = $props(), x = $state({ b: 1, a: { z: 1, y: 2 } });
	const lines = {
		c: 1,
		b: 2,

		a: 3,
	};
</script>

<p style={{ b: 1, a: 2 }} {...{ d: 1, c: 2 }} onclick={() => ({ f: 1, e: 2 })}>{x[{ h: 1, g: 2 } as any]}</p>
{#each [{ b: 1, a: 2 }] as { b, a }, i ({ k: 1, j: 2 })}{b}{@const o = {
	n: 1,

	m: 2,
	l: 3,
}}{o}{/each}
{#await { b: 1, a: 2 } then { b, a = { d: 1, c: 2 } }}{b}{a}{/await}
{#snippet s({ b, a } = { b: 1, a: 2 })}{b}{a}{/snippet}
{@render s({ b: 1, a: 2 })}
{@html { b: 1, a: 2 }}
{#if { b: 1, a: 2 }}a{:else if { d: 1, c: 2 }}b{/if}
{#key { b: 1, a: 2 }}a{/key}
<svelte:element this={{ b: 1, a: 2 }} use:x={{ d: 1, c: 2 }} class:a={{ f: 1, e: 2 }} style:color={{ h: 1, g: 2 }} />
