<svelte:options runes={false} />

<script lang="ts">
	let a = 0;
	let e = 0;
	const later = (): Promise<void> => Promise.resolve();
	async function update() {
		await later();
		a += 1;
	}
	$: {
		a;
		update();
	}
	$: if (a) {
		e = (await later()) === undefined ? 1 : 0;
	}
</script>

<p>{a}{e}</p>
