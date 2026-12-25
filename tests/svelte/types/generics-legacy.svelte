<script lang="ts" generics="T, /* the key */ K extends keyof T">
	interface $$Props { items: T[]; key: K }
	interface $$Slots { default: { item: T } }
	export let items: T[];
	export let key: K
</script>

{#each items as item}<slot {item}>{item[key]}</slot>{/each}
