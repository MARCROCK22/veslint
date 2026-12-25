<script lang="ts">
  let a = $state(1 | 2);
  a |= 0;
  const list = [1];
</script>
<input bind:value={a} title={a | 0} />
<button onclick={() => (a ^= 1)}>{~a}</button>
{#if a & 1}{#each list.filter((x) => x << 1) as item, i (item | i)}{item >> 1}{/each}{/if}
{#snippet row(x = a | 1)}{x}{/snippet}
{@render row(a & 2)}
