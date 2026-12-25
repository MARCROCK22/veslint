<script module lang="ts">
	export const shared = null;
</script>

<script lang="ts">
	let { value, call }: { value: string | null; call: (value: unknown) => unknown } = $props();
	let é = $state(null);
	let element: HTMLElement | null = null;
	const gl = document.createElement('canvas').getContext('webgl')!;
	gl.useProgram(null);
	document.createAttributeNS(null, 'a');
	document.body.onclick = null;
	function read() { return null; }
	document.body.id = null;
	$: doubled = null;
</script>

{#if value == null}{null}{:else if value === null}é{null}{/if}
<button onclick={null} title={value ?? null} class:on={value != null}>{call(null)}{read()}</button>
<button onclick={() => { let other = null; document.body.onclick = null; return null; }} bind:this={element}>{Object.create(null)}</button>
{#each [null] as item}{item}{/each}
{#each null as item}{item}{/each}
{#await null then done}{done}{/await}
{#snippet row(cell: string | null = null)}{@const other = null}{cell}{other}{/snippet}
{@render row(null)}
{@html null}
{#key null}{shared}{é}{doubled}{/key}
