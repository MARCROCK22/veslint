<script module lang="ts">
  export const flip = (n: number) => n*-1;
</script>
<script lang="ts">
  let { size, big }: { size: number; big: bigint } = $props();
  /* ñ 😀 */ const less = size / -1;
</script>
<p title={size * -1}>{-1 * size} {less} {big * -1}</p>
{#if size * -1}{@const x = (size + 1) * -1}{x}{/if}
