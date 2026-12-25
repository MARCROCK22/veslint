<script module lang="ts">
	declare function check(value: number): Promise<boolean>;
	const shared = new Set<number>();
	shared.values().filter(async value => value);
</script>

<script lang="ts">
	const set = new Set<number>();
	const named = async (value: number) => value > 1;
	set.values().filter(async value => value);
	set.values().some(check);
	shared.values().every(named);
	set.values().every(value => value > 1);
</script>

<button onclick={() => set.values().forEach(async value => {})}>a</button>
{set.values().some(check)}
{#each set.values().filter(named) as value}
	{shared.values().find(async item => item === value)}
{/each}
