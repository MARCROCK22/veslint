<script module lang="ts">
	export const load = (promise: Promise<number>) => promise.catch(e => console.log(e));
</script>

<script lang="ts">
	const { promise }: { promise: Promise<number> } = $props();
	const error = 1;
	try { console.log(promise); } catch (err: unknown) { console.log(err); }
	promise.then(() => {}, reason => console.log(reason, error));
</script>

<button onclick={() => promise.catch(e => console.log(e))}>{error}</button>
<button onclick={() => { try { console.log(1); } catch (e) { console.log(e); } }}>b</button>
{#await promise then value}{value}{:catch e}{e}{/await}
{#await promise}wait{:then value}{value}{:catch err}{err.message}{/await}
{#each [promise] as e (e)}{e.catch(e => 1)}{/each}
{#snippet row(e: Error)}{e.message}{/snippet}
{@render row(new Error('a'))}
