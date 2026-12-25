<script lang="ts" generics="T extends { id: U }, U extends string | number = string, const K extends keyof T = keyof T">
	import type { Snippet } from 'svelte';
	interface Props { items: T[]; key: K; row?: Snippet<[T, U]> }
	export type Row = T & { id: U }
	type Other = { a: T }
	let { items, key, row }: Props = $props();
	export function first(): T | undefined { return items[0] }
</script>

{#each items as item (item.id)}
	{@render row?.(item, item.id)}{String(item[key])}
{/each}
