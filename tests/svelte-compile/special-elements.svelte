<svelte:window onresize={() => {}} />
<svelte:document onclick={() => {}} />
<svelte:body onclick={() => {}} />
<svelte:head><title>a {b}</title></svelte:head>
<svelte:boundary onerror={() => {}}>{#snippet failed()}x{/snippet}{#snippet pending()}y{/snippet}</svelte:boundary>
<svelte:component this={C} />
<svelte:self />
<svelte:fragment>x</svelte:fragment>
<script>
	let { b, C } = $props();
</script>
