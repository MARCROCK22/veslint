<script lang="ts">
  import { writable } from 'svelte/store';
  const name = 'x', text: string = name, count = 1, value: unknown = 1;
  function tag(strings: TemplateStringsArray, ...values: unknown[]) { return strings.join(String(values)); }
  export let shown = `${text}`;
  const store = writable(`${'a'}`);
  $: reactive0 = `${text}`;
  $: reactive1 = `${'a'}`;
  $: reactive2 = `a${1}b`;
  $: reactive3 = `${name}`;
  $: reactive4 = `${value}`;
  $: reactive5 = `${count}`;
  $: reactive6 = `${text}a`;
  $: reactive7 = (`${text}`);
  $: reactive8 = `a${/* c */ 'b'}`;
  $: reactive9 = tag`${text}`;
  $: {
    console.log(`${text}`, `${'a'}`, `a${1}b`, `${name}`, `${value}`, `${count}`, `${text}a`, (`${text}`), `a${/* c */ 'b'}`, tag`${text}`);
  }
  $: if (shown) console.log($store, `${text}`);
</script>

<button on:click={() => console.log(`${text}`)} title={String($store)} bind:this={shown}>{reactive0}{`${text}`}</button>
<button on:click={() => console.log(`${'a'}`)} title={String($store)} bind:this={shown}>{reactive1}{`${'a'}`}</button>
<button on:click={() => console.log(`a${1}b`)} title={String($store)} bind:this={shown}>{reactive2}{`a${1}b`}</button>
<button on:click={() => console.log(`${name}`)} title={String($store)} bind:this={shown}>{reactive3}{`${name}`}</button>
<button on:click={() => console.log(`${value}`)} title={String($store)} bind:this={shown}>{reactive4}{`${value}`}</button>
<button on:click={() => console.log(`${count}`)} title={String($store)} bind:this={shown}>{reactive5}{`${count}`}</button>
<button on:click={() => console.log(`${text}a`)} title={String($store)} bind:this={shown}>{reactive6}{`${text}a`}</button>
<button on:click={() => console.log((`${text}`))} title={String($store)} bind:this={shown}>{reactive7}{(`${text}`)}</button>
<button on:click={() => console.log(`a${/* c */ 'b'}`)} title={String($store)} bind:this={shown}>{reactive8}{`a${/* c */ 'b'}`}</button>
<button on:click={() => console.log(tag`${text}`)} title={String($store)} bind:this={shown}>{reactive9}{tag`${text}`}</button>
