<!-- svelte-ignore a11y_missing_attribute -->
<!-- plain -->
<!-- svelte-ignore a11y_distracting_elements -->

<img src="a" />
text
<!-- svelte-ignore a11y_missing_attribute -->
text
<img src="a" />
<!-- svelte-ignore a11y_missing_attribute -->
<script>
	let a = 1;
</script>
<img src="a" />
<!-- svelte-ignore a11y_missing_attribute -->
{a}<img src="a" />
<div>
	<!-- svelte-ignore a11y_missing_attribute, a11y_distracting_elements -->
	{#if a}<img src="a" /><marquee>x</marquee>{/if}
</div>
<!-- svelte-ignore a11y-missing-attribute nope -->
<img src="a" />
