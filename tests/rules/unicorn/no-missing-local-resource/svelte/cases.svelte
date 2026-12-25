<script module lang="ts">
	export const first = new URL('../assets/logo.svg', import.meta.url);
	export const second = new URL('../assets/LOGO.svg', import.meta.url);
</script>

<script lang="ts">
	const third = new URL('./missing.svg', import.meta.url);
	const fourth = new URL("../Guide.md?a", import.meta.url);
</script>

<img src="./missing.svg" alt={new URL('./missing.svg', import.meta.url).href} />
<a href={new URL("../Guide.md?a", import.meta.url).href}>{fourth}{third}</a>
{#if new URL(`../Assets/logo.svg`, import.meta.url)}{new URL('../assets/\u004cogo.svg', import.meta.url)}{/if}
<style>
	p {
		background: url("./missing.svg");
	}
</style>
