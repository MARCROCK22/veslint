<script>
	let items = [1, 2];
	const more = [{ a: 1 }];
</script>
{#each more as m}
	<input bind:value={m.a} />
{/each}
{#each items as item}
	<input bind:value={item} />
	<button onclick={() => (item = 2)}>x</button>
{/each}
