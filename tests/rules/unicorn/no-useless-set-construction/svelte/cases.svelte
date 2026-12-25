<script module lang="ts">
  const shared = new Set(['é😀']);
  export const all = shared.union(new Set(shared));
</script>

<script lang="ts">
  const own = new Set(['a']);
  const both = new Set(own.union(shared))
  new Set(own.values()).isSubsetOf(shared)
</script>

<p title={String(new Set(own.union(shared)))}>ñ {new Set(own).isSubsetOf(shared)}</p>
{#each new Set(own.union(shared)) as x}{x}{/each}
{#if own.isSubsetOf(new Set(shared))}a{/if}
