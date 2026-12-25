<script module lang="ts">
	declare function load(): number;
	new Promise(resolve => resolve(load()));
</script>

<script lang="ts">
	new Promise(resolve => resolve(load()));
	(new Promise(resolve => { resolve(load()); }));
	Promise.resolve().then(load);
	new Promise(resolve => resolve(1));
	const stored = new Promise(resolve => resolve(load()));
</script>

<button onclick={() => new Promise(resolve => resolve(load()))}>a</button>
<button onclick={() => { return(new Promise(resolve => resolve(load()))); }}>a</button>
{Promise.resolve().then(load)}
{(new Promise(resolve => resolve(load())))}
{((new Promise(resolve => resolve(load()))))}
{(/* a */ new Promise(resolve => resolve(load())))}
<p title={(new Promise(resolve => resolve(load())))} class="a {(new Promise(resolve => resolve(load())))}">a</p>
{#each [load()] as value ((new Promise(resolve => resolve(load()))))}{value}{/each}
{#await new Promise(resolve => resolve(load())) then value}{value}{/await}
{#each [1] as Promise}{new Promise(resolve => resolve(load()))}{/each}
