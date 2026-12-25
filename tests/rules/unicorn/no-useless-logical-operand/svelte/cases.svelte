<script module lang="ts">
	const shared = true && 'é'.length;
</script>

<script lang="ts">
	let { value }: { value: boolean } = $props();
	const text = false || String(value)
	true && [1].includes(1)
</script>

{true && /x/}
<div>{true && /x/ && value}</div>
{ true && /x/}
{(true && /x/)}
{true && (/x/)}
<div title={true && /x/}></div>
<p class:on={value && true}>{false || shared}{text && true}</p>
{#if value && true}é{:else if true && text}{text}{/if}
<button onclick={() => true && value}>x</button>
