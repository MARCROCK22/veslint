<script module lang="ts">
  const wrong = (Array as any).foo;
</script>
<script lang="ts">
  /* ñ 😀 */ const other = (Math.PI as any)();
</script>
<p title={Array.foo}>{Math.foo} {wrong} {other}</p>
{#if Object.foo}{@const x = 'a'.foo}{x}{/if}
