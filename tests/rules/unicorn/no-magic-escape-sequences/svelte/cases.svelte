<script module lang="ts">
  export const inModule = ['a \u00A0', '\u00A0', '\\u00A0 \n', `\u00A0`];
</script>
<script lang="ts">
  const name = 'x';
  function tag(strings: TemplateStringsArray) { return strings.join(''); }
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['a \u00A0', `\xA0${name}\u{2060}`, '\u00A0', tag`\u00A0`, '\\u00A0 \n', `\u00A0`]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = 'a \u00A0') {
    use('a \u00A0', `\xA0${name}\u{2060}`, '\u00A0', tag`\u00A0`, '\\u00A0 \n', `\u00A0`);
    return value;
  }
</script>

{#if shown && use('a \u00A0')}
  {@const local = `\xA0${name}\u{2060}`}
  <p title={'\u00A0'} data-a="a {tag`\u00A0`} b" class:on={use('\\u00A0 \n')} style:color={use(`\u00A0`) ? local : null}>{'a \u00A0'}</p>
{:else}
  <button onclick={() => { read(); use(`\xA0${name}\u{2060}`); }}>{use('\u00A0')}</button>
{/if}
<p title={'a \u00A0'} data-b="{'a \u00A0'}">{'a \u00A0'}</p>
<p title={`\xA0${name}\u{2060}`} data-b="{`\xA0${name}\u{2060}`}">{`\xA0${name}\u{2060}`}</p>
<p title={'\u00A0'} data-b="{'\u00A0'}">{'\u00A0'}</p>
<p title={tag`\u00A0`} data-b="{tag`\u00A0`}">{tag`\u00A0`}</p>
<p title={'\\u00A0 \n'} data-b="{'\\u00A0 \n'}">{'\\u00A0 \n'}</p>
<p title={`\u00A0`} data-b="{`\u00A0`}">{`\u00A0`}</p>
{#each [tag`\u00A0`] as item (use(item, '\\u00A0 \n'))}
  {item}
{/each}
{#key `\u00A0`}<i></i>{/key}
{#await Promise.resolve('a \u00A0') then result}{result}{/await}
{#snippet row(value: unknown, more = `\xA0${name}\u{2060}`)}{value}{more}{/snippet}
{@render row('\u00A0')}
{@html tag`\u00A0`}
<p {...{ title: String('\\u00A0 \n') }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
