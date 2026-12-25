<script lang="ts">
	import { effect } from './stores';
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

<p>{a}{$effect}</p>
