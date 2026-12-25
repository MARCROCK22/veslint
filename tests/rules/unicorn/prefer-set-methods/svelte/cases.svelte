<script module lang="ts">
  const shared = new Set(['é😀']);
  const own = new Set(['a']);
  export const all = new Set([...shared, ...own]);
</script>

<script lang="ts">
  const common = new Set([...own].filter(x => shared.has(x)));
  const isSubset = [...own].every(x => shared.has(x));
</script>

<p title={String(new Set([...shared, ...own]))}>ñ {[...own].some(x => shared.has(x))}</p>
{#if own.intersection(shared).size === 0}a{/if}
{#each [...own].filter(x => !shared.has(x)) as x}{x}{/each}
