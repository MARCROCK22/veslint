<script lang="ts">
  import { writable } from 'svelte/store';
  const name = 'x';
  function tag(strings: TemplateStringsArray) { return strings.join(''); }
  export let shown = 'a \u00A0';
  const store = writable(`\xA0${name}\u{2060}`);
  $: reactive0 = 'a \u00A0';
  $: reactive1 = `\xA0${name}\u{2060}`;
  $: reactive2 = '\u00A0';
  $: reactive3 = tag`\u00A0`;
  $: reactive4 = '\\u00A0 \n';
  $: reactive5 = `\u00A0`;
  $: {
    console.log('a \u00A0', `\xA0${name}\u{2060}`, '\u00A0', tag`\u00A0`, '\\u00A0 \n', `\u00A0`);
  }
  $: if (shown) console.log($store, 'a \u00A0');
</script>

<button on:click={() => console.log('a \u00A0')} title={String($store)} bind:this={shown}>{reactive0}{'a \u00A0'}</button>
<button on:click={() => console.log(`\xA0${name}\u{2060}`)} title={String($store)} bind:this={shown}>{reactive1}{`\xA0${name}\u{2060}`}</button>
<button on:click={() => console.log('\u00A0')} title={String($store)} bind:this={shown}>{reactive2}{'\u00A0'}</button>
<button on:click={() => console.log(tag`\u00A0`)} title={String($store)} bind:this={shown}>{reactive3}{tag`\u00A0`}</button>
<button on:click={() => console.log('\\u00A0 \n')} title={String($store)} bind:this={shown}>{reactive4}{'\\u00A0 \n'}</button>
<button on:click={() => console.log(`\u00A0`)} title={String($store)} bind:this={shown}>{reactive5}{`\u00A0`}</button>
