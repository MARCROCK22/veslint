<script>
	// svelte-ignore state_referenced_locally, nope
	let { a } = $props();
	// svelte-ignore state_referenced_locally (why)
	let b = $state(a);
	/* svelte-ignore state_referenced_locally */
	let c = $state(a);
	let d = $state(a);
</script>
<!-- svelte-ignore a11y-missing-attribute -->
<img src="a" />
<!-- svelte-ignore a11y_missing_attribute a11y_x -->
<img src="a" />
<!-- svelte-ignore a11y_missing_attribute, a11y_mising_attribute -->
<img src="a" />
{b}{c}{d}
