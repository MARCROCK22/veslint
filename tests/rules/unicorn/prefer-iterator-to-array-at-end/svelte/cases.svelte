<script module lang="ts">
  const map = new Map([['é😀', 1]]);
  export const shared = map.keys().toArray().map((x) => x + 'é😀');
</script>

<script lang="ts">
  const { iterator }: { iterator: IteratorObject<number> } = $props();
  const own = $derived(iterator
    .toArray()
    .filter((x) => x > 1));
</script>

<p title={map.keys().toArray().map((x) => x).join()}>ñ {iterator.toArray().map((x) => x)}</p>
{#each iterator.toArray().flatMap((x) => [x]) as x}{x}{/each}
