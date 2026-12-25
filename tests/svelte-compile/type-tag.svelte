<script lang="ts">
	let { a }: { a: number } = $props();
</script>
{type T = { a: number }}
{interface I { a: T }}
{const x: T = { a }}
{x.a}
