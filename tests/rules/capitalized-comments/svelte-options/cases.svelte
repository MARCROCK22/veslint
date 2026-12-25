<!-- lowercase html -->
<script module lang="ts">
	// lowercase in the module
	export const a = 1; /* after code */
</script>

<script lang="ts">/* first */ const b = 2; // after
	// lowercase
	// second
	/* at the end */</script>

<!-- lowercase in the markup -->
<p title={/* in an attribute */ String(a)} /* in a tag */ onclick={() => { /* in a handler */ b; // a line
	// second line
}}>{/* in a mustache */ b /* after */}{b}</p>
{#each /* in each */ [1] as item}{item}{@const c = /* in const */ 1}{c}{/each}
{#if /* in if */ b}{@html /* in html */ 'a'}{/if}
{#snippet row(/* in parameters */ d: number)}{d}{/snippet}
{@render row(/* in render */ 1)}

<style>
	/* lowercase in a style */
</style>
