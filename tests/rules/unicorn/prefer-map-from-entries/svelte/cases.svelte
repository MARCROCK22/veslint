<script module lang="ts">
  const shared = Object.fromEntries([['é😀', 1]]);
  export const read = () => shared['é😀'];
</script>

<script lang="ts">
  const own = Object.fromEntries(Object.entries({ñ: 1}));
  const value = own.ñ;
  const inTemplate = Object.fromEntries([['a', 1]]);
  const inChain = Object.fromEntries([['a', 1]]);
</script>

<p title={String(inTemplate.a)}>ñ {Object.keys(inTemplate)}</p>
{#if inTemplate.b}{inChain?.a}{shared.c}{/if}
{#each Object.values(inTemplate) as x}{x}{/each}
