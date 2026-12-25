<script lang="ts">
  import { writable } from 'svelte/store';
  const text: string = 'x', search = 'a', number = 1;
  export let shown = text.trim().startsWith('a');
  const store = writable(text.trim().endsWith(search));
  $: reactive0 = text.trim().startsWith('a');
  $: reactive1 = text.trim().endsWith(search);
  $: reactive2 = text.trim().startsWith(' a');
  $: reactive3 = text.trimStart().startsWith('a');
  $: reactive4 = text.trim().split(/\s+/);
  $: reactive5 = text.trim().length;
  $: reactive6 = text.trim() === '';
  $: reactive7 = text.trim().trimEnd();
  $: {
    console.log(text.trim().startsWith('a'), text.trim().endsWith(search), text.trim().startsWith(' a'), text.trimStart().startsWith('a'), text.trim().split(/\s+/), text.trim().length, text.trim() === '', text.trim().trimEnd());
  }
  $: if (shown) console.log($store, text.trim().startsWith('a'));
</script>

<button on:click={() => console.log(text.trim().startsWith('a'))} title={String($store)} bind:this={shown}>{reactive0}{text.trim().startsWith('a')}</button>
<button on:click={() => console.log(text.trim().endsWith(search))} title={String($store)} bind:this={shown}>{reactive1}{text.trim().endsWith(search)}</button>
<button on:click={() => console.log(text.trim().startsWith(' a'))} title={String($store)} bind:this={shown}>{reactive2}{text.trim().startsWith(' a')}</button>
<button on:click={() => console.log(text.trimStart().startsWith('a'))} title={String($store)} bind:this={shown}>{reactive3}{text.trimStart().startsWith('a')}</button>
<button on:click={() => console.log(text.trim().split(/\s+/))} title={String($store)} bind:this={shown}>{reactive4}{text.trim().split(/\s+/)}</button>
<button on:click={() => console.log(text.trim().length)} title={String($store)} bind:this={shown}>{reactive5}{text.trim().length}</button>
<button on:click={() => console.log(text.trim() === '')} title={String($store)} bind:this={shown}>{reactive6}{text.trim() === ''}</button>
<button on:click={() => console.log(text.trim().trimEnd())} title={String($store)} bind:this={shown}>{reactive7}{text.trim().trimEnd()}</button>
