<script module lang="ts">
  const text: string = 'x';
  export const inModule = [text.toString(), (1).toString()];
</script>
<script lang="ts">
  const count = 1, other_: string = 'x', list = [1], value: unknown = 1, maybe: number | undefined = count;
  let { shown }: { shown: boolean } = $props();
  const all = $derived([count.toString(), text.toString(), list.length.toString(), list.toString(), (1).toString(), count.toString(10), maybe?.toString(), (count + 1).toString(), `${count.toString()}`, list[0].toString()]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = count.toString()) {
    use(count.toString(), text.toString(), list.length.toString(), list.toString(), (1).toString(), count.toString(10), maybe?.toString(), (count + 1).toString(), `${count.toString()}`, list[0].toString());
    return value;
  }
</script>

{#if shown && use(count.toString())}
  {@const local = text.toString()}
  <p title={list.length.toString()} data-a="a {list.toString()} b" class:on={use((1).toString())} style:color={use(count.toString(10)) ? local : null}>{maybe?.toString()}</p>
{:else}
  <button onclick={() => { read(); use((count + 1).toString()); }}>{use(`${count.toString()}`)}</button>
{/if}
{#if shown && use(list[0].toString())}
  {@const local = count.toString()}
  <p title={text.toString()} data-a="a {list.length.toString()} b" class:on={use(list.toString())} style:color={use((1).toString()) ? local : null}>{count.toString(10)}</p>
{:else}
  <button onclick={() => { read(); use(maybe?.toString()); }}>{use((count + 1).toString())}</button>
{/if}
<p title={count.toString()} data-b="{count.toString()}">{count.toString()}</p>
<p title={text.toString()} data-b="{text.toString()}">{text.toString()}</p>
<p title={list.length.toString()} data-b="{list.length.toString()}">{list.length.toString()}</p>
<p title={list.toString()} data-b="{list.toString()}">{list.toString()}</p>
<p title={(1).toString()} data-b="{(1).toString()}">{(1).toString()}</p>
<p title={count.toString(10)} data-b="{count.toString(10)}">{count.toString(10)}</p>
<p title={maybe?.toString()} data-b="{maybe?.toString()}">{maybe?.toString()}</p>
<p title={(count + 1).toString()} data-b="{(count + 1).toString()}">{(count + 1).toString()}</p>
<p title={`${count.toString()}`} data-b="{`${count.toString()}`}">{`${count.toString()}`}</p>
<p title={list[0].toString()} data-b="{list[0].toString()}">{list[0].toString()}</p>
{#each [`${count.toString()}`] as item (use(item, list[0].toString()))}
  {item}
{/each}
{#key count.toString()}<i></i>{/key}
{#await Promise.resolve(text.toString()) then result}{result}{/await}
{#snippet row(value: unknown, more = list.length.toString())}{value}{more}{/snippet}
{@render row(list.toString())}
{@html (1).toString()}
<p {...{ title: String(count.toString(10)) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
