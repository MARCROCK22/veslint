<script module lang="ts">
	const m = await Promise.resolve(1);
</script>

<script lang="ts">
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

<p>{a}{m}</p>
