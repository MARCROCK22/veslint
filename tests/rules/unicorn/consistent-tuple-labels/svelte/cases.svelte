<script module lang="ts">
  export type Pair = [first: 'ñ', string];
</script>

<script lang="ts">
  const pair: ['😀', second: string] = ['😀', 'a'];
</script>

<p title={(pair as unknown as [a: string, string])[0]}>😀 {pair}</p>
{#snippet row(cell: [a: string, number])}{cell[0]}{/snippet}
{@render row(['a', 1])}
