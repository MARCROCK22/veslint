<script module lang="ts">
  const text: string = 'x';
  export const inModule = [text.charAt(0) === 'ab', 'ab' !== text[0], text[0] === 'a', text.charAt(1) !== ''];
</script>
<script lang="ts">
  const other_: string = 'x', long = 'ab', list = ['ab'];
  let { shown }: { shown: boolean } = $props();
  const all = $derived([text.charAt(0) === 'ab', 'ab' !== text[0], text.at(-1) == long, text[0] === 'a', list[0] === 'ab', text.charAt(1) !== '']);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = text.charAt(0) === 'ab') {
    use(text.charAt(0) === 'ab', 'ab' !== text[0], text.at(-1) == long, text[0] === 'a', list[0] === 'ab', text.charAt(1) !== '');
    return value;
  }
</script>

{#if shown && use(text.charAt(0) === 'ab')}
  {@const local = 'ab' !== text[0]}
  <p title={text.at(-1) == long} data-a="a {text[0] === 'a'} b" class:on={use(list[0] === 'ab')} style:color={use(text.charAt(1) !== '') ? local : null}>{text.charAt(0) === 'ab'}</p>
{:else}
  <button onclick={() => { read(); use('ab' !== text[0]); }}>{use(text.at(-1) == long)}</button>
{/if}
<p title={text.charAt(0) === 'ab'} data-b="{text.charAt(0) === 'ab'}">{text.charAt(0) === 'ab'}</p>
<p title={'ab' !== text[0]} data-b="{'ab' !== text[0]}">{'ab' !== text[0]}</p>
<p title={text.at(-1) == long} data-b="{text.at(-1) == long}">{text.at(-1) == long}</p>
<p title={text[0] === 'a'} data-b="{text[0] === 'a'}">{text[0] === 'a'}</p>
<p title={list[0] === 'ab'} data-b="{list[0] === 'ab'}">{list[0] === 'ab'}</p>
<p title={text.charAt(1) !== ''} data-b="{text.charAt(1) !== ''}">{text.charAt(1) !== ''}</p>
{#each [text[0] === 'a'] as item (use(item, list[0] === 'ab'))}
  {item}
{/each}
{#key text.charAt(1) !== ''}<i></i>{/key}
{#await Promise.resolve(text.charAt(0) === 'ab') then result}{result}{/await}
{#snippet row(value: unknown, more = 'ab' !== text[0])}{value}{more}{/snippet}
{@render row(text.at(-1) == long)}
{@html text[0] === 'a'}
<p {...{ title: String(list[0] === 'ab') }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
