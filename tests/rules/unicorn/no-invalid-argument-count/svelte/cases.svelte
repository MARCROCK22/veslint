<script module lang="ts">
  export function outer(text: string) { return text; }
  outer('ñ', 1);
</script>

<script lang="ts">
  const inner = () => '😀';
  inner(1); outer('a', 2); parseInt('1', 2, 3);
</script>

<p title={outer('a', 1)}>😀 {inner(1)} {parseInt('1', 2, 3)}</p>
{#snippet row(cell: number)}{cell}{/snippet}
{@render row(1, 2)}
{#each [inner(1)] as item}{@const local = () => item}{local(1)}{/each}
