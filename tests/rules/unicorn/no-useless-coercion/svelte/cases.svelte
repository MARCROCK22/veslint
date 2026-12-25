<script module lang="ts">
	const shared = String('é');
</script>

<script lang="ts">
	let { value, items }: { value: boolean; items: { disabled?: boolean; ready: boolean }[] } = $props();
	const text = shared + ''
	const flag = !!value;
	function read(): boolean {
		return Boolean(value === flag);
	}
	function inferred() { return Boolean(value === flag); }
</script>

{#each items as item}<button disabled={!!item.disabled} aria-hidden={!!item.ready}>{String(text)}</button>{/each}
<p title={shared.toString()} class:on={!!(value === flag)}>{+text.length}{!!read()}{inferred()}</p>
{#snippet row(flag: boolean, name: string)}{!!flag}{String(name)}{Boolean(flag)}{/snippet}
{@render row(value, text)}
{#await Promise.resolve(value) then done}{!!done}{Boolean(done)}{/await}
