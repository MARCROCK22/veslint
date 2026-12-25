<script module lang="ts">
  function size(text: string, times: number) { return text.length * times; }
  export const total = size('ñ', 1) + size('a', 1);
</script>

<script lang="ts">
  const inner = (text: string, mark = '😀') => text + mark;
  const first = inner('a');
  const shown = (text: string) => text;
  const local = (text: string, copy = text) => copy;
  const third = shown('a') + local('a') + local('b');
</script>

<p title={shown('a')}>😀 {inner('b', '😀')} {first} {third}</p>
{#each [1] as item}{@const cell = (value: number, extra: number) => value + extra}{cell(item, 1)}{cell(1, 1)}{/each}
{#snippet row(cell: number)}{cell}{/snippet}
{@render row(1)}
{@render row(1)}
