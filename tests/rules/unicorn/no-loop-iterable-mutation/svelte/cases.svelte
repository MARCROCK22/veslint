<script module lang="ts">
  const items = [1, 2];
  for (const item of items) {
    items.push(item);
  }
</script>

<script lang="ts">
  const list = new Set([1, 2]);
  function run() {
    for (const item of list) {
      list.delete(item);
      list.add(item);
      console.log('ñ😀');
      list.clear();
    }
    for (const item of items) items.pop();
  }
</script>

<button onclick={() => { for (const item of list) { run(); list.add(1); list.delete(item); list.add(item); } }}>ñ😀</button>
{#each items as item}{items.push(item)}{/each}
