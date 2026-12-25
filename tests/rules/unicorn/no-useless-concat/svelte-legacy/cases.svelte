<script lang="ts">
  import { writable } from 'svelte/store';
  const name = 'x';
  export let shown = 'a' + 'b';
  const store = writable(name + 'a' + `b`);
  $: reactive0 = 'a' + 'b';
  $: reactive1 = name + 'a' + `b`;
  $: reactive2 = `${name}` + 'c';
  $: reactive3 = ('a' + 'b') + name;
  $: reactive4 = 'a' + name;
  $: reactive5 = 'a' + ('b' as string);
  $: reactive6 = '$' + '{a}';
  $: {
    console.log('a' + 'b', name + 'a' + `b`, `${name}` + 'c', ('a' + 'b') + name, 'a' + name, 'a' + ('b' as string), '$' + '{a}');
  }
  $: if (shown) console.log($store, 'a' + 'b');
</script>

<button on:click={() => console.log('a' + 'b')} title={String($store)} bind:this={shown}>{reactive0}{'a' + 'b'}</button>
<button on:click={() => console.log(name + 'a' + `b`)} title={String($store)} bind:this={shown}>{reactive1}{name + 'a' + `b`}</button>
<button on:click={() => console.log(`${name}` + 'c')} title={String($store)} bind:this={shown}>{reactive2}{`${name}` + 'c'}</button>
<button on:click={() => console.log(('a' + 'b') + name)} title={String($store)} bind:this={shown}>{reactive3}{('a' + 'b') + name}</button>
<button on:click={() => console.log('a' + name)} title={String($store)} bind:this={shown}>{reactive4}{'a' + name}</button>
<button on:click={() => console.log('a' + ('b' as string))} title={String($store)} bind:this={shown}>{reactive5}{'a' + ('b' as string)}</button>
<button on:click={() => console.log('$' + '{a}')} title={String($store)} bind:this={shown}>{reactive6}{'$' + '{a}'}</button>
