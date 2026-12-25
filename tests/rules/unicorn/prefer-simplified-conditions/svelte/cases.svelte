<script module lang="ts">
	const shared = 'é'.length === 1;
	const first = (shared && !shared) || (shared && shared !== null);
</script>

<script lang="ts">
	let { a, b, c, text }: { a: boolean; b: boolean; c: boolean; text: string } = $props();
	const last = !(!a && !b)
	const same = a || (a && b)
</script>

{#if !(!text && !b)}é{:else if (text && a) || (text && b)}{last}{/if}
{#if d || (text && a) || (text && b)}é{/if}
<p class:on={(a && b) || (a && c)} title={!(!a && !b) ? 'x' : ''}>{a || (a && b)}{first}{same}</p>
{(text && a) || (text && b)}
{!(/x/.test(text) !== a && !b)}
