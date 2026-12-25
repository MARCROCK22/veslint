<script lang="ts">
  import { writable } from 'svelte/store';
  const name = 'x';
  export let shown = 0XaB;
  const store = writable(1E3);
  $: reactive0 = 0XaB;
  $: reactive1 = 1E3;
  $: reactive2 = 0xffn;
  $: reactive3 = 0B11;
  $: reactive4 = 0xAB;
  $: reactive5 = `${0Xab}`;
  $: reactive6 = -1.5E-3;
  $: {
    console.log(0XaB, 1E3, 0xffn, 0B11, 0xAB, `${0Xab}`, -1.5E-3);
  }
  $: if (shown) console.log($store, 0XaB);
</script>

<button on:click={() => console.log(0XaB)} title={String($store)} bind:this={shown}>{reactive0}{0XaB}</button>
<button on:click={() => console.log(1E3)} title={String($store)} bind:this={shown}>{reactive1}{1E3}</button>
<button on:click={() => console.log(0xffn)} title={String($store)} bind:this={shown}>{reactive2}{0xffn}</button>
<button on:click={() => console.log(0B11)} title={String($store)} bind:this={shown}>{reactive3}{0B11}</button>
<button on:click={() => console.log(0xAB)} title={String($store)} bind:this={shown}>{reactive4}{0xAB}</button>
<button on:click={() => console.log(`${0Xab}`)} title={String($store)} bind:this={shown}>{reactive5}{`${0Xab}`}</button>
<button on:click={() => console.log(-1.5E-3)} title={String($store)} bind:this={shown}>{reactive6}{-1.5E-3}</button>
