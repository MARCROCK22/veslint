<script module lang="ts">
  const text: string = 'x';
  export const inModule = [text.trim().startsWith('a'), text.trim().startsWith(' a'), text.trimStart().startsWith('a'), text.trim().split(/\s+/), text.trim().length, text.trim() === '', text.trim().trimEnd()];
</script>
<script lang="ts">
  const other_: string = 'x', search = 'a', number = 1;
  let { shown }: { shown: boolean } = $props();
  const all = $derived([text.trim().startsWith('a'), text.trim().endsWith(search), text.trim().startsWith(' a'), text.trimStart().startsWith('a'), text.trim().split(/\s+/), text.trim().length, text.trim() === '', text.trim().trimEnd()]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = text.trim().startsWith('a')) {
    use(text.trim().startsWith('a'), text.trim().endsWith(search), text.trim().startsWith(' a'), text.trimStart().startsWith('a'), text.trim().split(/\s+/), text.trim().length, text.trim() === '', text.trim().trimEnd());
    return value;
  }
</script>

{#if shown && use(text.trim().startsWith('a'))}
  {@const local = text.trim().endsWith(search)}
  <p title={text.trim().startsWith(' a')} data-a="a {text.trimStart().startsWith('a')} b" class:on={use(text.trim().split(/\s+/))} style:color={use(text.trim().length) ? local : null}>{text.trim() === ''}</p>
{:else}
  <button onclick={() => { read(); use(text.trim().trimEnd()); }}>{use(text.trim().startsWith('a'))}</button>
{/if}
{#if shown && use(text.trim().endsWith(search))}
  {@const local = text.trim().startsWith(' a')}
  <p title={text.trimStart().startsWith('a')} data-a="a {text.trim().split(/\s+/)} b" class:on={use(text.trim().length)} style:color={use(text.trim() === '') ? local : null}>{text.trim().trimEnd()}</p>
{:else}
  <button onclick={() => { read(); use(text.trim().startsWith('a')); }}>{use(text.trim().endsWith(search))}</button>
{/if}
<p title={text.trim().startsWith('a')} data-b="{text.trim().startsWith('a')}">{text.trim().startsWith('a')}</p>
<p title={text.trim().endsWith(search)} data-b="{text.trim().endsWith(search)}">{text.trim().endsWith(search)}</p>
<p title={text.trim().startsWith(' a')} data-b="{text.trim().startsWith(' a')}">{text.trim().startsWith(' a')}</p>
<p title={text.trimStart().startsWith('a')} data-b="{text.trimStart().startsWith('a')}">{text.trimStart().startsWith('a')}</p>
<p title={text.trim().split(/\s+/)} data-b="{text.trim().split(/\s+/)}">{text.trim().split(/\s+/)}</p>
<p title={text.trim().length} data-b="{text.trim().length}">{text.trim().length}</p>
<p title={text.trim() === ''} data-b="{text.trim() === ''}">{text.trim() === ''}</p>
<p title={text.trim().trimEnd()} data-b="{text.trim().trimEnd()}">{text.trim().trimEnd()}</p>
{#each [text.trim().startsWith(' a')] as item (use(item, text.trimStart().startsWith('a')))}
  {item}
{/each}
{#key text.trim().split(/\s+/)}<i></i>{/key}
{#await Promise.resolve(text.trim().length) then result}{result}{/await}
{#snippet row(value: unknown, more = text.trim() === '')}{value}{more}{/snippet}
{@render row(text.trim().trimEnd())}
{@html text.trim().startsWith('a')}
<p {...{ title: String(text.trim().endsWith(search)) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
