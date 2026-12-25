<script lang="ts">
  import { writable } from 'svelte/store';
  import escapeStringRegexp from 'escape-string-regexp';
  import { escapeRegExp } from 'lodash';
  import * as lodash from 'lodash-es';
  const text: string = 'x';
  export let shown = escapeStringRegexp(text);
  const store = writable(escapeRegExp(text));
  $: reactive0 = escapeStringRegexp(text);
  $: reactive1 = escapeRegExp(text);
  $: reactive2 = lodash.escapeRegExp(text);
  $: reactive3 = text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  $: reactive4 = escapeStringRegexp();
  $: reactive5 = text.replace(/[.*+?^$]/g, '\\$&');
  $: {
    console.log(escapeStringRegexp(text), escapeRegExp(text), lodash.escapeRegExp(text), text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), escapeStringRegexp(), text.replace(/[.*+?^$]/g, '\\$&'));
  }
  $: if (shown) console.log($store, escapeStringRegexp(text));
</script>

<button on:click={() => console.log(escapeStringRegexp(text))} title={String($store)} bind:this={shown}>{reactive0}{escapeStringRegexp(text)}</button>
<button on:click={() => console.log(escapeRegExp(text))} title={String($store)} bind:this={shown}>{reactive1}{escapeRegExp(text)}</button>
<button on:click={() => console.log(lodash.escapeRegExp(text))} title={String($store)} bind:this={shown}>{reactive2}{lodash.escapeRegExp(text)}</button>
<button on:click={() => console.log(text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'))} title={String($store)} bind:this={shown}>{reactive3}{text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}</button>
<button on:click={() => console.log(escapeStringRegexp())} title={String($store)} bind:this={shown}>{reactive4}{escapeStringRegexp()}</button>
<button on:click={() => console.log(text.replace(/[.*+?^$]/g, '\\$&'))} title={String($store)} bind:this={shown}>{reactive5}{text.replace(/[.*+?^$]/g, '\\$&')}</button>
