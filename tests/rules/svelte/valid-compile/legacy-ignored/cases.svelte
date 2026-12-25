<!-- svelte-ignore legacy_mode_deprecated -->
<svelte:options runes={false} />

<script lang="ts">
	export let a = 1;
	$: b = a * 2;
</script>

<p>{b}</p>
