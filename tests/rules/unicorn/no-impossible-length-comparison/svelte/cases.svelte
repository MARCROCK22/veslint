<script module lang="ts">
	const none = -1;
</script>

<script lang="ts">
	let { items }: { items: string[] } = $props();
	const never = items.length < 0
</script>

<p title={items.length === none ? 'é' : ''}>{never}{items.length >= 0}</p>
{#if 0 > items.length}é{/if}
