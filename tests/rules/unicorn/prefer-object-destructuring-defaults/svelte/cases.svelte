<script module lang="ts">
  export const { size } = { size: 1, ...globalThis };
</script>

<script lang="ts">
  const props: { a?: number; b?: string } = $props();
  const { a, b: text } = { a: 1, b: 'ñ 😀', ...props };
  function read(options: { c?: number }) {
    const { c } = { c: 1, ...options };
    return c;
  }
</script>

<button onclick={() => { const { d } = { d: 1, ...props }; read({ c: d }); }}>{a}{text}</button>
{#each [props] as item (item)}
  {@const { a } = { a: 1, ...item }}
  {a}
{/each}
