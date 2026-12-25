<script module lang="ts">
	export const inModule = ['b', 'a'];
</script>

<script lang="ts">
	const names = ['delta', 'alpha', 'charlie'];
	function inner(): string[] {
		const untouched = ['b', 'a'];
		return untouched;
	}
	function show(list: string[]): void {
		console.log(list, names, inModule, inner());
	}
</script>

{#each ['a', 'b', 'c'] as item}<b>{item}</b>{/each}
{#each ['c', 'b', 'a'] as item}<b>{item}</b>{/each}
<button on:click={() => show(['a', 'b'])}>desc</button>
<button on:click={() => show(['b', 'a'])}>fine</button>
<p>{['b', 'a'].join()}</p>
