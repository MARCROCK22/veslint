<script lang="ts">
  const list = [1];
  const call = (f: () => unknown) => f();
  call(() => { call(() => {}); });
</script>
{#each list.map((x) => [x].map((y) => y)) as item}
  <button onclick={() => call(() => call(() => item))}>{call(() => item)}</button>
  {#each item as inner}{call(() => call(() => inner))}{/each}
{/each}
{#snippet row(x: number)}{call(() => call(() => x))}{/snippet}
{@render row(1)}
