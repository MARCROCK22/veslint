<svelte:head><title>😀</title></svelte:head>

<script module lang="ts">
	export const b: number = 1;
	enum C { D }
</script>

<script lang="ts">
	let a: any = $state(1);
	const { c, d: [e, c] }: any = a;
</script>

<p>{a}{e}</p>
