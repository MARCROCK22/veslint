<script module lang="ts">
  export const abs = (n: number) => (n < 0 ? -n : n);
</script>
<script lang="ts">
  let { size, limit, big }: { size: number; limit: number; big: bigint } = $props();
  /* ñ 😀 */ const out = $derived(size > limit || size < -limit);
</script>
<p title={size < 0 ? -size : size}>{size > 0 ? size : -size} {out} {big < 0 ? -big : big}</p>
{#if size > limit || size < -limit}a{/if}
