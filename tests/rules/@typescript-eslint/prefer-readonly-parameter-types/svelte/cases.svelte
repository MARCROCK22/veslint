<script lang="ts">
  // The parameters of {#each}, {#snippet}… are of no function; the ones of the functions in them are.
  const inScript = (list: string[]) => list;
  let { items, promise }: { items: string[][]; promise: Promise<string[]> } = $props();
</script>
{#snippet own(list: string[], call: (inner: string[]) => void, o = { m(x: string[]) { return x; } })}{list}{call(list)}{o.m(list)}{/snippet}
{#each items as item, index (item)}{index}{((x: string[]) => x)(item)}{/each}
{#await promise then value}{value}{inScript(value)}{:catch error}{error}{/await}
{@render own([], () => {})}
