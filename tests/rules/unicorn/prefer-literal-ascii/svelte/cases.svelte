<script module lang="ts">
  export const inModule = ['\x41', '\u{44}\x5c', /\x41/.source, '\x27', `\x60`];
</script>
<script lang="ts">
  const name = 'x';
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['\x41', `\x42 ${name}\u0043`, '\u{44}\x5c', /\x41/.source, '\x27', `\x60`]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = '\x41') {
    use('\x41', `\x42 ${name}\u0043`, '\u{44}\x5c', /\x41/.source, '\x27', `\x60`);
    return value;
  }
</script>

{#if shown && use('\x41')}
  {@const local = `\x42 ${name}\u0043`}
  <p title={'\u{44}\x5c'} data-a="a {/\x41/.source} b" class:on={use('\x27')} style:color={use(`\x60`) ? local : null}>{'\x41'}</p>
{:else}
  <button onclick={() => { read(); use(`\x42 ${name}\u0043`); }}>{use('\u{44}\x5c')}</button>
{/if}
<p title={'\x41'} data-b="{'\x41'}">{'\x41'}</p>
<p title={`\x42 ${name}\u0043`} data-b="{`\x42 ${name}\u0043`}">{`\x42 ${name}\u0043`}</p>
<p title={'\u{44}\x5c'} data-b="{'\u{44}\x5c'}">{'\u{44}\x5c'}</p>
<p title={/\x41/.source} data-b="{/\x41/.source}">{(/\x41/.source)}</p>
<p title={'\x27'} data-b="{'\x27'}">{'\x27'}</p>
<p title={`\x60`} data-b="{`\x60`}">{`\x60`}</p>
{#each [/\x41/.source] as item (use(item, '\x27'))}
  {item}
{/each}
{#key `\x60`}<i></i>{/key}
{#await Promise.resolve('\x41') then result}{result}{/await}
{#snippet row(value: unknown, more = `\x42 ${name}\u0043`)}{value}{more}{/snippet}
{@render row('\u{44}\x5c')}
{@html /\x41/.source}
<p {...{ title: String('\x27') }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
