<script module lang="ts">
	const shared = { b: 'é' } as { b?: string; c?: string } | undefined;
</script>

<script lang="ts">
	let { a }: { a?: { b?: string; c?: string } } = $props();
	const text = a?.b && a?.c
</script>

<p title={a?.b || a!.c}>{text}{shared?.b && shared?.c}</p>
{#if a?.b && a?.['c']}é{/if}
