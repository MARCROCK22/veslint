<script lang="ts">
	import * as t from './t';
	import { action, fade, flip } from './t';
	const maybe = t as typeof t | undefined;
	let items = [1];
</script>

<div use:action use:t.action={{ a: 1 }} use:t.nested.action={1}></div>
<div transition:fade in:t.fade={{ duration: 1 }} out:t.nested.fade|local></div>
{#each items as item (item)}<div animate:flip animate:t.flip={{ duration: item }}>{maybe}</div>{/each}
<div class:active={items.length} class:items style:color={items[0]} style:width="{items[0]}px"></div>
<button on:click on:click|once={() => items} onclick={(e) => e.currentTarget}></button>
