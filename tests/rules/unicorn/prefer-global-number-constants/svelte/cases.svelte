<script module lang="ts">
  export const limit = Number.POSITIVE_INFINITY;
</script>
<script lang="ts">
  /* ñ 😀 */ let none = $state(Number.NaN);
</script>
<p title={Number.NaN}>{Number.POSITIVE_INFINITY} {none}</p>
{#if none === Number.NEGATIVE_INFINITY}{@const x = Number.NaN}{x}{/if}
