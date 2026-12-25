<script context="module" lang="ts">
	export const shared = 1;
</script>

<!-- svelte-ignore legacy_mode_deprecated -->
<script lang="ts">
	// svelte-ignore legacy_mode_deprecated
	export let a = shared;
</script>

<p>{a}{$$restProps.b}</p>
