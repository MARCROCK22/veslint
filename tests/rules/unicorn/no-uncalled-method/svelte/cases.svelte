<script module lang="ts">
  const words = ['ñ'];
  export const first = words.map;
</script>

<script lang="ts">
  const text = '😀';
  const trimmed = text.trim, called = text.trim();
  let { items }: { items: string[] } = $props();
</script>

<p title={text.trim}>😀 {words.map} {trimmed} {called} {text.trim()} {items.join}</p>
{#each words as word}{word.trim}{word.trim()}{/each}
{#if text.trim}ñ{/if}
