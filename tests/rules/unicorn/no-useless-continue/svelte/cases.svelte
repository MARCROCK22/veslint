<script module lang="ts">
  const items = [1, 2];
  for (const item of items) {
    console.log(item);
    continue;
  }
</script>

<script lang="ts">
  const list = [1, 2, 3];
  for (const item of list) {
    if (item) {
      console.log('ñ😀', item);
      continue;
    }
  }
  function run() {
    while (list.length) {
      list.pop();
      continue;
    }
  }
</script>

<button onclick={() => { for (const item of list) { run(); continue; } }}>ñ😀</button>
{#each list as item}{item}{/each}
