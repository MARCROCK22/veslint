<script lang="ts">
	import { writable } from 'svelte/store';
	const state = writable(0);
	let a = 0;
	const later = (): Promise<void> => Promise.resolve();
	async function update() {
		await later();
		a += 1;
	}
	$: {
		a;
		update();
	}
</script>

<p>{a}{$state}</p>
