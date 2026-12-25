<script module lang="ts">
  declare const other: string;
  export const known = /^ñ/.test(other);
</script>

<script lang="ts">
  let { text, any }: { text: string; any: any } = $props();
  const found = $derived(/^ñ 😀/.test(text) || text.indexOf('a') === 0);
  const maybe = $derived(/^a/.test(any));
</script>

<p title={String(text.indexOf('a') === 0)} hidden={/^a/.test(text)}>{found}{maybe}{!/a$/.test(text)}{!/^a/.test(any)}</p>
{#if /^a/.test(text)}{text.slice(0, 1) === 'a'}{:else if 'a' !== text.slice(-1)}{any}{/if}
{#if (text + 'a').indexOf('a') !== 0}a{/if}
{'a' === String(any()).slice(0, 1)}
<button onclick={() => /^a/.test(any)}>a</button>
