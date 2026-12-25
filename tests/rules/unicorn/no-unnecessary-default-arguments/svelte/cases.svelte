<script module lang="ts">
  export function outer(text = 'ñ', { size = 1 }: { size?: number } = {}) { return text + size; }
  outer('ñ'); outer('a', { size: 1 });
</script>

<script lang="ts">
  const inner = (text = '😀') => text;
  const first = inner('😀') + outer('ñ', { size: 1 });
  let { items = ['a'] }: { items?: string[] } = $props();
</script>

<p title={inner('😀')}>😀 {outer('ñ')} {first} {outer('a', { size: 1 })}</p>
{#each items as inner}{inner}{inner('😀')}{outer('ñ')}{/each}
{#each items as item}{@const local = (value = 1) => value + item}{local(1)}{/each}
{#snippet row(cell = 1)}{cell}{/snippet}
{@render row(1)}
