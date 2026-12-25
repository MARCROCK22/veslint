<script module lang="ts">
	const shared = !('é'.length === 1);
</script>

<script lang="ts">
	let { value }: { value: string } = $props();
	const same = !(value === 'é')
	!(value === 'x')
</script>

{!(/x/.test(value) === true)}
{(!(/x/.test(value) === true))}
<p class:on={!(value !== 'x')}>{#if !(value === 'é')}{shared}{:else if !(same !== shared)}{same}{/if}</p>
