<script lang="ts">
	import type { Snippet } from 'svelte';
	interface Props { a: string; b?: number; children?: Snippet; row: Snippet<[string]> }
	let { a, b = $bindable(1), children, row, ...rest }: Props = $props();
	const doubled = $derived(b * 2);
	const by = $derived.by(() => a.length);
	const typed = $derived<Map<string, number>>(new Map([[a, b]]));
	let count = $state<number | null>(null);
	let raw = $state.raw([a]);
	$effect(() => { $inspect(count, raw); });
</script>

{@render children?.()}{@render row(a)}
<p {...rest} onclick={() => (count = doubled)}>{by}{typed.size}{raw}</p>
