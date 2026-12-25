<script module lang="ts">
  export const shared = new Set(['é😀', 'é😀']);
</script>

<script lang="ts">
  const x = 1;
  const own = new Set([x, 1, , ,]);
</script>

<p title={String(new Set([1, 1]))}>ñ {new Set([x, x]).size}</p>
{#each new Set(['ñ', 'ñ']) as y}{y}{/each}
<button onclick={() => new Set([own, own])}>a</button>
