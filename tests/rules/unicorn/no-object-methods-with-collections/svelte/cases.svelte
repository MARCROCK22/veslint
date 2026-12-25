<script module lang="ts">
  const shared = new Map<string, string>();
  export const keys = Object.keys(shared);
</script>

<script lang="ts">
  const seen = new Set(['é😀']);
  const values = () => Object.values(seen);
</script>

<p title={Object.keys(shared).join()}>ñ {Object.entries(seen)}</p>
{#each Object.keys(shared) as x}{x}{/each}
{#each Object.values(new Set(['é'])) as x}{x}{/each}
