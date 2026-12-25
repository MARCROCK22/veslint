<script lang="ts">
	import { writable } from 'svelte/store';
	export let store = writable(1);
	export let other = writable<string>('a')
	$other = 'b';
	$: double = $store * 2
	$: $other = String(double);
</script>

{$store}{$other}{double}
<slot name="a" /><slot />{$$slots.a}
