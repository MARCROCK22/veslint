<script module lang="ts">
	const shared = /é/.test('é') === true;
</script>

<script lang="ts">
	let { value }: { value: boolean } = $props();
	const same = value === false
</script>

{(/x/.test('x')) === true}
{String(value).includes('x') === true}
<p class:on={value !== true}>{(same && value) === false}</p>
{#if shared === true}é{:else if (same && value) === false}{same}{/if}
