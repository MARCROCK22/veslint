<script lang="ts">
	import { writable } from 'svelte/store';
	export let some_prop = 1;
	export let other_prop: string;
	export { some_local as exported_name };
	const some_store = writable(0);
	let some_local = 1;
	$: reactive_value = some_prop + $some_store;
	$: ({ reactive_key } = { reactive_key: 1 } as any);
	$: { const block_value = some_local; console.log(block_value); }
	$some_store = 2;
</script>

<div on:click={() => (some_local = 2)} on:custom_event>{reactive_value}{reactive_key}{$$props.some_name}</div>
<slot some_slot={some_local} name="slot_name" />
<svelte:window bind:innerWidth={undeclared_width} />
