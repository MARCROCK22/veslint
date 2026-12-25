<script lang="ts">
	declare const x: typeof $derived;
	let y = x as unknown as typeof $props;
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

<p>{a}{y}</p>
