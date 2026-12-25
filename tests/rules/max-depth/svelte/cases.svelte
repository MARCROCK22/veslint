<script lang="ts">
  let count = $state(0);
  const list = [1];
  if (count) { if (list) count = 1; }
  function run() {
    for (const x of list) if (x) count = x;
  }
</script>
{#if count}
  {#each list as item}
    {#if item}
      <button onclick={() => { if (item) { if (count) { run(); } } }}>{item}</button>
    {/if}
  {/each}
{/if}
