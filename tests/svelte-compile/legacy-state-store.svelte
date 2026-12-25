<script>
	import { writable } from 'svelte/store';
	let s = writable(1);
	function f() { s = writable(2); }
</script>
<button onclick={f}>{$s}</button>
