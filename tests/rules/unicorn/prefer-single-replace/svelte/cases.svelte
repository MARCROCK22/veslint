<script module lang="ts">
  export const known = 'ñ'.replaceAll('a', 'x').replaceAll('b', 'x');
</script>

<script lang="ts">
  let { text }: { text: string } = $props();
  const clean = $derived(text.replaceAll('a', '😀').replace(/b/g, '😀'));
</script>

<p title={text.replaceAll('a', 'x').replaceAll('b', 'x')}>{clean}{text.replaceAll('a', 'x').replaceAll(']', 'x')}</p>
{#if (text + 'a').replaceAll('a', 'x').replaceAll('b', 'x')}a{/if}
{#each text.replaceAll('a', 'x').replaceAll('b', 'x').split('') as letter, index (index)}{letter}{/each}
