<script module lang="ts">
  import { moduleUnused, moduleUsed } from './m';
  const inModule = 1;
  export const exported = 1;
  export function outer(a: number, b: number) { return b; }
</script>
<script lang="ts">
  import Component from './C.svelte';
  import Unused from './U.svelte';
  import { action, transition, unusedAction } from './n';
  let { used, unused, renamed: local = 1, ...rest }: any = $props();
  let count = $state(0);
  let written = $state(0);
  let bound = $state('');
  let element: any;
  const derived = $derived(count + 1);
  const store = moduleUsed; const storeUnused = 1;
  type Unread = 1; interface Read { a: string }
  $effect(() => { written = 1; });
  function handler(event: Event) { count++; }
  function never() {}
</script>
<Component {used} />
<input bind:value={bound} bind:this={element} use:action transition:transition onclick={handler} />
<p>{$store}</p>
{#each [1, 2] as item, index (index)}<p>{item}</p>{/each}
{#each [1, 2] as unusedItem, unusedIndex}<p>a</p>{/each}
{#each [{ a: 1, b: 2 }] as { a, b }}<p>{a}</p>{/each}
{#await Promise.resolve(1) then value}<p>a</p>{:catch error}<p>b</p>{/await}
{#snippet row(a: Read, b: number)}<p>{a}</p>{/snippet}
{#snippet unusedRow()}<p>a</p>{/snippet}
{@render row({ a: '' }, 1)}
<Component let:slotted><button onclick={(event) => {}} onfocus={(a, b) => b}>{((c) => 1)(1)}</button></Component>
