<script module lang="ts">
  export const table = { a: 1, b: 2 };
  const { a: first } = table;
  export const again = [first, table.a];
</script>

<script lang="ts">
  let { value }: { value: { a: number; b: string } } = $props();
  const source = { a: 1, b: 'ñ 😀' };
  const { a, b } = source;
  const sum = source.a + 1;
  const { b: text } = value;
  const twice = value.b + text;
  function read() {
    const { a } = value;
    return [source.a, source.b, value.a, a];
  }
</script>

{#if source.a}{source.b}{a}{b}{sum}{twice}{/if}
<button onclick={() => read()} title={source.b}>{table.a}</button>
{#each [source] as item (item.a)}
  {@const { a } = item}
  {item.a}{a}
{/each}
