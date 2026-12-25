<script module lang="ts">
  declare const valueA: unknown;
  const isErrorA = valueA instanceof Error;
</script>
<script lang="ts">
  declare const valueB: unknown;
  const isErrorB = valueB instanceof Error;
</script>
<button onclick={() => { valueB instanceof Error; }}>a</button>
