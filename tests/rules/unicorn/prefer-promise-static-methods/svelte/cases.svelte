<script module lang="ts">
	const known = 1;
	new Promise(resolve => resolve(known));
</script>

<script lang="ts">
	let count = $state(0);
	const constant = 2;
	new Promise(resolve => resolve(1));
	new Promise((resolve, reject) => reject(count));
	new Promise(resolve => resolve(known));
	new Promise(resolve => resolve(constant));
	new Promise(resolve => resolve(count));
</script>

<button onclick={() => new Promise(resolve => resolve(1))}>a</button>
{new Promise(resolve => resolve(known))}
{new Promise(resolve => resolve(constant))}
{#await new Promise((_, reject) => reject(count)) then value}{value}{/await}
{#each [1] as Promise}{new Promise(resolve => resolve(1))}{/each}
