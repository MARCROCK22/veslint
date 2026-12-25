<script lang="ts">
	let count = 0;
	const items = [1, 2];
	function top(): number {
		return count + items.length;
	}
	const arrow = () => count;
	function outer(value: number): () => number {
		function nested(): number {
			return value;
		}
		return nested;
	}
</script>

<button on:click={() => (count += 1)} title={String(() => count)}>{top()}{arrow()}{outer(1)()}</button>
{#each items.filter((item) => item > count) as item}
	<button on:click={() => items.push(item)}>{item}</button>
{/each}
