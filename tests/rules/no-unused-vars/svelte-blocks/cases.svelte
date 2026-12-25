<script lang="ts">
  import Component from './C.svelte';
  export let prop: number;
  let a = 1;
  $: used = a * prop;
  $: unusedComputed = a * 3;
  $: ({ x, y } = { x: a, y: a });
</script>
<p>{used}{x}</p>
{#each [1] as item}{@const unusedConst = item}{@const { c, d } = { c: 1, d: 2 }}<p>{c}</p>{/each}
<Component let:first let:second let:third={fourth} let:fifth={{ f, g }} let:sixth={[h]}><p>{second}{f}</p></Component>
{#each [1] as item , index }<p>e</p>{/each}
{#each [1] as item (1)}<p>f</p>{/each}
{#each [1] as item, index (item)}<p>g</p>{/each}
{#each [[1]] as [i]}<p>h</p>{/each}
{#each [{ j: 1 }] as { j }, k}<p>{k}</p>{/each}
{#each [[1, 2]] as [l, m]}<p>{m}</p>{/each}
{#each [{ n: 1 }] as { n: { o }, ...p }}<p>i</p>{/each}
{#snippet one(q: any)}<p>j</p>{/snippet}
{#snippet two(q: any /* k */ , r: any)}<p>{r}</p>{/snippet}
{#snippet three({ s }: any, [t]: any, u = 1, ...v: any)}<p>k</p>{/snippet}
{#snippet four()}<p>n</p>{/snippet}
{@render one(1)}{@render two(1, 2)}{@render three(1, 2)}
{#await Promise.resolve({ w: 1 }) then { w }}<p>o</p>{:catch { message }}<p>p</p>{/await}
{#key a}{#if a}{@const z = 1}<p>q</p>{/if}{/key}
