<p>{early ? 1 : 2}</p>
<script module lang="ts">
  export const shared = (x: number) => (x ? 1 : 2);
</script>
<script lang="ts">
  const list = [1, 2];
  let early = $state(1);
  function pick(x = 1) {
    if (x) return early;
    return 2;
  }
  class Local {
    field = early || 1;
    static { list && 1; }
  }
  $effect(() => {
    if (early) pick();
  });
</script>
{#each list as item, i (item ? item : i)}
  <button onclick={() => (item ? pick(item) : pick())}>{item || i}</button>
  {#if item && i}
    <button onclick={function () { return i || item; }}>{i ?? item}</button>
  {:else if item}
    {@const next = () => item || 2}
    {next()}
  {/if}
{/each}
{#snippet row(x: number, y = 1)}
  <i title={x ? 'a' : 'b'}>{[1].map((z) => z || y)}</i>
{/snippet}
{@render row(early || 1)}
