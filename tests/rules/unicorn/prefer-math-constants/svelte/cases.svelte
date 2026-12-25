<script module lang="ts">
  const circle = 2 * 3.14;
</script>
<script lang="ts">
  /* ñ 😀 */ let base = $state(2.718);
</script>
<p title={3.14}>{3.14 * 2} {circle} {base}</p>
{#if base > 1.4142}{@const x = -0.7071}{x}{/if}
