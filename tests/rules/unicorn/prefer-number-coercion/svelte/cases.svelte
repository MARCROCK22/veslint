<script module lang="ts">
  export const read = (text: string) => parseInt(text, 10);
</script>
<script lang="ts">
  let { text }: { text: string } = $props();
  /* ñ 😀 */ const size = $derived(parseFloat(text));
</script>
<p title={String(parseInt(text, 10))}>{parseFloat(text)} {size}</p>
{#if Number.parseInt(text, 10)}{@const x = Number.parseFloat(text)}{x}{/if}
