<script>
	// svelte-ignore legacy_mode_deprecated
	export let a;
	$: b = a;
</script>
{b}
