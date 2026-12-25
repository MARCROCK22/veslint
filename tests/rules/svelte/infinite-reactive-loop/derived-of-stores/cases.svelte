<script lang="ts">
	import { derived } from 'svelte/store';
	const b = $derived(derived);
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

<p>{a}{b}</p>
