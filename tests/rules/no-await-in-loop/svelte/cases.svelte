<script lang="ts">
  async function run() { while (list.length) { await run(); } }
  const list = [1];
</script>
{#each list as item}
  <button onclick={async () => { await run(); for (const x of list) await x; }}>{item}</button>
{/each}
