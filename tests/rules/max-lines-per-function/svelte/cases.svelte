<p>{[1].map((x) => {
  // c

  return x;
})}</p>
<script lang="ts">
  const list = [1];
  function run() {
    // c

    return 1;
  }
</script>
{#each list as item}
  <button onclick={() => {
    run();

    // c
    run();
  }}>{item}</button>
{/each}
{#snippet row(
  x: number,
  y: number,
)}
  <i>{x + y}</i>
{/snippet}
{@render row(1, 2)}
