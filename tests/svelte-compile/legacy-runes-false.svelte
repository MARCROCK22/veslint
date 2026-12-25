<svelte:options runes={false} />
<script>
	export let a;
	$: b = a;
</script>
{b}
