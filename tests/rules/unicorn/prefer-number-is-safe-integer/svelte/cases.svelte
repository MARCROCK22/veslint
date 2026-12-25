<script module lang="ts">
  export const whole = (n: number) => Math.floor(n) === n;
</script>
<script lang="ts">
  let { size }: { size: number } = $props();
  /* ñ 😀 */ const other = $derived(size % 1 === 0);
</script>
<p title={String(Number.isInteger(size))}>{size % 1 === 0} {other}</p>
{#if size === Math.trunc(size)}{@const x = Number.isInteger(size)}{x}{/if}
