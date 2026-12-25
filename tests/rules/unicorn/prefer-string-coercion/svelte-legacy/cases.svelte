<script lang="ts">
  import { writable } from 'svelte/store';
  const count = 1, text: string = 'x', list = [1], value: unknown = 1, maybe: number | undefined = count;
  export let shown = count.toString();
  const store = writable(text.toString());
  $: reactive0 = count.toString();
  $: reactive1 = text.toString();
  $: reactive2 = list.length.toString();
  $: reactive3 = list.toString();
  $: reactive4 = (1).toString();
  $: reactive5 = count.toString(10);
  $: reactive6 = maybe?.toString();
  $: reactive7 = (count + 1).toString();
  $: reactive8 = `${count.toString()}`;
  $: reactive9 = list[0].toString();
  $: {
    console.log(count.toString(), text.toString(), list.length.toString(), list.toString(), (1).toString(), count.toString(10), maybe?.toString(), (count + 1).toString(), `${count.toString()}`, list[0].toString());
  }
  $: if (shown) console.log($store, count.toString());
</script>

<button on:click={() => console.log(count.toString())} title={String($store)} bind:this={shown}>{reactive0}{count.toString()}</button>
<button on:click={() => console.log(text.toString())} title={String($store)} bind:this={shown}>{reactive1}{text.toString()}</button>
<button on:click={() => console.log(list.length.toString())} title={String($store)} bind:this={shown}>{reactive2}{list.length.toString()}</button>
<button on:click={() => console.log(list.toString())} title={String($store)} bind:this={shown}>{reactive3}{list.toString()}</button>
<button on:click={() => console.log((1).toString())} title={String($store)} bind:this={shown}>{reactive4}{(1).toString()}</button>
<button on:click={() => console.log(count.toString(10))} title={String($store)} bind:this={shown}>{reactive5}{count.toString(10)}</button>
<button on:click={() => console.log(maybe?.toString())} title={String($store)} bind:this={shown}>{reactive6}{maybe?.toString()}</button>
<button on:click={() => console.log((count + 1).toString())} title={String($store)} bind:this={shown}>{reactive7}{(count + 1).toString()}</button>
<button on:click={() => console.log(`${count.toString()}`)} title={String($store)} bind:this={shown}>{reactive8}{`${count.toString()}`}</button>
<button on:click={() => console.log(list[0].toString())} title={String($store)} bind:this={shown}>{reactive9}{list[0].toString()}</button>
