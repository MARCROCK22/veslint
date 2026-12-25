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
{!(!/x/.test(text) && !/y/.test(text))}
{!(!/x/.test(text) || !/y/.test(text))}
{(!(!/x/.test(text) && !/y/.test(text)))}
{!(!(/x/.test(text)) && !/y/.test(text))}
{/* keep */ !(!/x/.test(text) && !/y/.test(text))}
<div title={!(!/x/.test(text) && !/y/.test(text))}></div>
{@html !(!/x/.test(text) && !/y/.test(text))}
{d || (a && b) || (a && c && text)}
{d && (a || b) && (a || c || text)}
{#if d || (a && b) || (a && c && text)}<p>é</p>{/if}
{#if d && (a || b) && (a || c || text)}<p>é</p>{/if}
{(/x/.test(text) === true && false) || (/x/.test(text) === true && true)}
