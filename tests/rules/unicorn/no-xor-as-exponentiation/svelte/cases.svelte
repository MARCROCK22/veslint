<script module lang="ts">
  const size = 2 ^ 8;
</script>
<script lang="ts">
  /* ñ 😀 */ const other = 10 ^ 3;
</script>
<p title={String(2 ^ 8)}>{2 ^ 8} {size} {other}</p>
{#if 2 ^ 1}{@const x = 10 ^ 2}{x}{/if}
