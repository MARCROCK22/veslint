<script module lang="ts">
  export const save = (map: Map<string, number>) => JSON.stringify(map);
</script>

<script lang="ts">
  const seen = new Set([1]);
  const text = JSON.stringify({ seen, big: 1n });
</script>

<a title={JSON.stringify(new Map())} href="/">
  {text} {JSON.stringify(seen)} {JSON.stringify({ a: [undefined] })}
</a>
{#if JSON.stringify(/a/)}yes{/if}
