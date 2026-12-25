<script module lang="ts">
  const map = new Map([['é😀', 1]]);
  export const shared = [...map.keys()].find((x) => x === 'é😀');
</script>

<script lang="ts">
  const { iterator, items }: { iterator: IteratorObject<number>; items: number[] } = $props();
  const own = $derived([...iterator].some((x) => x > 1));
  const list = $derived([...items].some((x) => x > 1));
  const part = $derived(iterator.toArray().slice(1, 3));
</script>

<p title={[...map.keys()].find((x) => x)}>ñ {iterator.toArray().slice(1)}</p>
{#each Array.from(iterator).slice(2) as x}{x}{/each}
