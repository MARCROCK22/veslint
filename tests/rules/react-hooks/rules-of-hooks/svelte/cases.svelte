<script lang="ts">
  declare function useThing(value?: unknown): number;
  const list = [1, 2];
  let shown = true;
  useThing();
  if (shown) {
    useThing();
  }
  function Component() {
    if (shown) {
      useThing();
    }
    return useThing();
  }
</script>

{#each list as item (useThing(item))}
  {useThing()}
{/each}
{#if shown}{useThing()}{/if}
{#snippet row(value: number)}{useThing(value)}{/snippet}
<button onclick={() => useThing()}>{Component()}</button>
{@render row(1)}
