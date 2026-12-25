<script lang="ts">
  let items: string[] = $state([]);
  if (items.length > 3) {
    return;
  }
  return;
</script>

<!-- What the template has is no statement for ESLint. -->
<p class={items[0]}>{items.length}</p>
{#if items.length > 1}
  {@const last = items.at(-1)}
  {@html last}
{:else if items.length > 0}
  {items[0]}
{/if}
{#each items as item, index (item)}
  {item}{index}
{/each}
{#await Promise.resolve(1) then value}{value}{/await}
{#key items}{@debug items}{/key}
{#snippet row(name: string)}<b>{name}</b>{/snippet}
{@render row('a')}
