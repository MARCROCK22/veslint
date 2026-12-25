<script module>
	import { writable } from 'svelte/store';
	let a = $state(1);
	export const f = () => a;
</script>
<script>
	const state = writable(1);
	$state;
</script>
<p>{$state}</p>
