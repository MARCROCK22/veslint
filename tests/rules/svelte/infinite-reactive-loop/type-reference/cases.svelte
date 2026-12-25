<script lang="ts">
	type T = typeof $state;
	let t: T | undefined;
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

<p>{a}{t}</p>
