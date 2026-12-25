<script lang="ts">
  import { writable } from 'svelte/store';
  const text: string = 'x', width = 5, other = 'y';
  export let shown = '0'.repeat(5 - text.length) + text;
  const store = writable(text + ' '.repeat(width - text.length));
  $: reactive0 = '0'.repeat(5 - text.length) + text;
  $: reactive1 = text + ' '.repeat(width - text.length);
  $: reactive2 = `${'0'.repeat(5 - text.length)}${text}`;
  $: reactive3 = '0'.repeat(5 - text.length) + text + other;
  $: reactive4 = 'ab'.repeat(5 - text.length) + text;
  $: reactive5 = '0'.repeat(Math.max(0, 5 - text.length)) + text;
  $: {
    console.log('0'.repeat(5 - text.length) + text, text + ' '.repeat(width - text.length), `${'0'.repeat(5 - text.length)}${text}`, '0'.repeat(5 - text.length) + text + other, 'ab'.repeat(5 - text.length) + text, '0'.repeat(Math.max(0, 5 - text.length)) + text);
  }
  $: if (shown) console.log($store, '0'.repeat(5 - text.length) + text);
</script>

<button on:click={() => console.log('0'.repeat(5 - text.length) + text)} title={String($store)} bind:this={shown}>{reactive0}{'0'.repeat(5 - text.length) + text}</button>
<button on:click={() => console.log(text + ' '.repeat(width - text.length))} title={String($store)} bind:this={shown}>{reactive1}{text + ' '.repeat(width - text.length)}</button>
<button on:click={() => console.log(`${'0'.repeat(5 - text.length)}${text}`)} title={String($store)} bind:this={shown}>{reactive2}{`${'0'.repeat(5 - text.length)}${text}`}</button>
<button on:click={() => console.log('0'.repeat(5 - text.length) + text + other)} title={String($store)} bind:this={shown}>{reactive3}{'0'.repeat(5 - text.length) + text + other}</button>
<button on:click={() => console.log('ab'.repeat(5 - text.length) + text)} title={String($store)} bind:this={shown}>{reactive4}{'ab'.repeat(5 - text.length) + text}</button>
<button on:click={() => console.log('0'.repeat(Math.max(0, 5 - text.length)) + text)} title={String($store)} bind:this={shown}>{reactive5}{'0'.repeat(Math.max(0, 5 - text.length)) + text}</button>
