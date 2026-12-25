<script module lang="ts">
  const shared = 1;
  export function outer(shared: number) { return shared; }
</script>
<script lang="ts">
  let { item, row: renamed }: { item: number; row: number } = $props();
  const shared2 = shared;
  const list = [1];
  function inner(list: number) { return list; }
  const value = $derived(list.map((value) => value));
</script>
{#each list as item, shared (item)}
  {@const list = item}
  <button onclick={(item) => { const shared = item; return shared; }}>{item}{shared}{list}</button>
{:else}
  {@const item = 1}{item}
{/each}
{#snippet row(item: number, list = 1)}{item}{list}{#each [1] as list}{list}{/each}{/snippet}
{#await Promise.resolve(1) then value}{value}{:catch list}{list}{/await}
<svelte:boundary>{#snippet failed(shared2)}{shared2}{/snippet}</svelte:boundary>
<div let:item>{item}{renamed}{inner(1)}{value}</div>
