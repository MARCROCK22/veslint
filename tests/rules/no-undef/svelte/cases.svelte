<script context="module" lang="ts">
  export const before = missing;
  $before;
</script>
<script lang="ts" generics="T extends MissingType">
  import { store } from './a';
  import type { Writable } from 'svelte/store';
  export let value: T;
  export let other: Missing = missing;
  let writable: Writable<string>;
  $store;
  $store = 1;
  $writable;
  $missing;
  $: implicit = missing2;
  $: implicit = implicit + 1;
  $: ({ destructured } = missing3);
  $$props;
  $$restProps;
  $$slots;
  $$Generic;
  window;
  type $$Events = {};
</script>
<Missing a={missing} {...missing2} on:click={missing3} bind:this={missing4} use:missing5 transition:missing6 animate:missing7 class:missing8 style:missing9 />
<p on:click={() => (missing = 1)} title="{missing}" {missing}>{value}{other}{$store}{$missing2}{implicit}{destructured}</p>
{#each missing as item, index (missingKey)}{item}{index}{/each}
{#await missing then result}{result}{:catch error}{error}{/await}
{#if missing}{before}{:else if missing2}{typeof missing3}{/if}
{@html missing}
{@const constant = missing}
{#key missing}<svelte:component this={missing} let:slot>{slot}</svelte:component>{/key}
{@debug missing}
