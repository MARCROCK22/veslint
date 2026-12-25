<script module lang="ts">
  'use strict';
  export let shared: any;
  shared;
</script>
<script lang="ts">
  'use strict';
  let { a, b }: { a: any; b: any } = $props();
  a;
  a && b();
  $: a;
  $: { b; }
  $effect(() => { a; b(); });
</script>
<button onclick={() => { a; 'x'; b(); }} onkeydown={() => a} {...a}>{a}{b, a}{a ? b : 1}</button>
{#if a}{b}{:else}{@html a}{/if}
{#each a as item}{item}{@const c = item}{c}{/each}
