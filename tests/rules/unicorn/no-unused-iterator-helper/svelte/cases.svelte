<script module lang="ts">
  const map = new Map([['é😀', 1]]);
  map.keys().map((x) => x + 'é😀');
</script>

<script lang="ts">
  const { iterator, items }: { iterator: IteratorObject<number>; items: number[] } = $props();
  function run() {
    iterator.map((x) => x);
    items.map((x) => x);
  }
</script>

<button onclick={() => { iterator.filter((x) => x); }}>ñ {iterator.map((x) => x)}</button>
<button onclick={() => iterator.map((x) => x)}>{void items.values().map((x) => x)}{run()}</button>
