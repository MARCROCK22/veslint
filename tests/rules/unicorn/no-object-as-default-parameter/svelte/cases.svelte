<script module lang="ts">
  export function outer(options = { text: 'ñ' }) { return options; }
</script>

<script lang="ts">
  const inner = ({ text } = { text: '😀' }) => text;
  let { a = { b: 1 } }: { a?: { b: number } } = $props();
</script>

<p title={((x = { y: 'ñ' }) => x.y)()}>😀 {inner()} {a.b} {(({ z } = { z: 1 }) => z)()}</p>
{#snippet row(cell = { a: 1 }, { b } = { b: 1 })}{cell.a}{b}{/snippet}
{@render row()}
