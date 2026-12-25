<script module lang="ts">
  declare const other: string;
  export const known = 'ñ 😀'.replace('a', other);
</script>

<script lang="ts">
  let { text, value, list }: { text: string; value: string; list: DOMTokenList } = $props();
  const clean = $derived(text.replaceAll('a', value) + text.replace('a', () => value));
  function escape(match: string) {
    return match + value;
  }
  list.replace('a', value);
</script>

<p title={text.replace('a', value)}>{clean}{text.replace('a', escape)}{text.replace('a', 'b')}</p>
{#each [text] as item (item)}{item.replace('a', item)}{/each}
{#snippet row(own: string)}{own.replace('a', own)}{/snippet}
{@render row(text)}
<button onclick={() => text.replace('a', row as never)}>a</button>
