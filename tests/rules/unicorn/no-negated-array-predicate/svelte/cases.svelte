<script module lang="ts">
  export const shared = [1];
  export const inModule = !shared.some(value => value > 1);
</script>

<script lang="ts">
  let { items, set }: { items: { a: number; b: string[] }[]; set: Set<number> } = $props();
  const array = [1, 2, 3];
  const missing = !array.some(value => value === 1)
  ![1].every(value => value)
  !(array.some(value => value))
  function test(...values: unknown[]) {
    return!items.every(item => !values.includes(item));
  }
</script>

<!-- keep -->{!array.some(value => test(value))}
<p title={!array.some(value => test(value))} class="a {!array.every(value => value) ? 'ñ' : '😀'}">{!array.some(value => !test(value))}</p>
<p class:a={!array.some(value => value)} style:color={!array.some(value => value) ? 'red' : 'blue'} {...!array.some(value => value) ? {} : {}}>{!array.some(value => !({}))}</p>
{#if !array.some(value => value)}<i>{!array.some(value => (value))}</i>{:else if !array.every(value => value)}<b>{@html !array.some(value => value)}</b>{/if}
{#each !array.some(value => value) ? items : [] as item (!item.b.some(value => value))}{!item.b.every(value => !value)}{/each}
{#if array}{@const inner = !array.some(value => value)}{inner}{/if}
{#snippet row(list: number[], other: Set<number>)}{!list.some(value => value)}{!other.some(value => value)}{/snippet}
{@render row(array, set)}
<button onclick={() => !array.some(value => value)} onfocus={() => { return !
  array.some(value => value) && test(1); }}>a</button>
<button onclick={() => { test(1)
  ![1].some(value => value); }}>b</button>
{!/a/.exec('a')!.some(value => value)}
{! /a/.exec('a')!.some(value => value) && test(1)}
{(!/a/.exec('a')!.some(value => value))}
{/* keep */ !/a/.exec('a')!.some(value => value)}
<p title={!/a/.exec('a')!.some(value => value)} data-a="b {!/a/.exec('a')!.some(value => value)}">{@html !/a/.exec('a')!.some(value => value)}</p>
{!{ array: [1] }.array.some(value => value)}
{!array.some(value => test(/* keep */ value))}{! /* keep */ array.some(value => test(value))}
{!set.some(value => value)}{!array.some(Boolean)}{!array.some(value => value)!}
