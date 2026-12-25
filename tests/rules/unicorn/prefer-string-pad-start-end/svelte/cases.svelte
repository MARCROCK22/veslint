<script module lang="ts">
  const text: string = 'x';
  export const inModule = ['0'.repeat(5 - text.length) + text, `${'0'.repeat(5 - text.length)}${text}`, 'ab'.repeat(5 - text.length) + text, '0'.repeat(Math.max(0, 5 - text.length)) + text];
</script>
<script lang="ts">
  const other_: string = 'x', width = 5, other = 'y';
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['0'.repeat(5 - text.length) + text, text + ' '.repeat(width - text.length), `${'0'.repeat(5 - text.length)}${text}`, '0'.repeat(5 - text.length) + text + other, 'ab'.repeat(5 - text.length) + text, '0'.repeat(Math.max(0, 5 - text.length)) + text]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = '0'.repeat(5 - text.length) + text) {
    use('0'.repeat(5 - text.length) + text, text + ' '.repeat(width - text.length), `${'0'.repeat(5 - text.length)}${text}`, '0'.repeat(5 - text.length) + text + other, 'ab'.repeat(5 - text.length) + text, '0'.repeat(Math.max(0, 5 - text.length)) + text);
    return value;
  }
</script>

{#if shown && use('0'.repeat(5 - text.length) + text)}
  {@const local = text + ' '.repeat(width - text.length)}
  <p title={`${'0'.repeat(5 - text.length)}${text}`} data-a="a {'0'.repeat(5 - text.length) + text + other} b" class:on={use('ab'.repeat(5 - text.length) + text)} style:color={use('0'.repeat(Math.max(0, 5 - text.length)) + text) ? local : null}>{'0'.repeat(5 - text.length) + text}</p>
{:else}
  <button onclick={() => { read(); use(text + ' '.repeat(width - text.length)); }}>{use(`${'0'.repeat(5 - text.length)}${text}`)}</button>
{/if}
<p title={'0'.repeat(5 - text.length) + text} data-b="{'0'.repeat(5 - text.length) + text}">{'0'.repeat(5 - text.length) + text}</p>
<p title={text + ' '.repeat(width - text.length)} data-b="{text + ' '.repeat(width - text.length)}">{text + ' '.repeat(width - text.length)}</p>
<p title={`${'0'.repeat(5 - text.length)}${text}`} data-b="{`${'0'.repeat(5 - text.length)}${text}`}">{`${'0'.repeat(5 - text.length)}${text}`}</p>
<p title={'0'.repeat(5 - text.length) + text + other} data-b="{'0'.repeat(5 - text.length) + text + other}">{'0'.repeat(5 - text.length) + text + other}</p>
<p title={'ab'.repeat(5 - text.length) + text} data-b="{'ab'.repeat(5 - text.length) + text}">{'ab'.repeat(5 - text.length) + text}</p>
<p title={'0'.repeat(Math.max(0, 5 - text.length)) + text} data-b="{'0'.repeat(Math.max(0, 5 - text.length)) + text}">{'0'.repeat(Math.max(0, 5 - text.length)) + text}</p>
{#each ['0'.repeat(5 - text.length) + text + other] as item (use(item, 'ab'.repeat(5 - text.length) + text))}
  {item}
{/each}
{#key '0'.repeat(Math.max(0, 5 - text.length)) + text}<i></i>{/key}
{#await Promise.resolve('0'.repeat(5 - text.length) + text) then result}{result}{/await}
{#snippet row(value: unknown, more = text + ' '.repeat(width - text.length))}{value}{more}{/snippet}
{@render row(`${'0'.repeat(5 - text.length)}${text}`)}
{@html '0'.repeat(5 - text.length) + text + other}
<p {...{ title: String('ab'.repeat(5 - text.length) + text) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
