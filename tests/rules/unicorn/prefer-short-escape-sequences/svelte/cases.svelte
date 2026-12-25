<script module lang="ts">
  export const inModule = ['\u000A', /\u000D/.source, '\u0000a \u00001', `${'\u000C'}`];
</script>
<script lang="ts">
  const name = 'x';
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['\u000A', `\u0009${name}`, /\u000D/.source, '\u0000a \u00001', `${'\u000C'}`]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = '\u000A') {
    use('\u000A', `\u0009${name}`, /\u000D/.source, '\u0000a \u00001', `${'\u000C'}`);
    return value;
  }
</script>

{#if shown && use('\u000A')}
  {@const local = `\u0009${name}`}
  <p title={/\u000D/.source} data-a="a {'\u0000a \u00001'} b" class:on={use(`${'\u000C'}`)} style:color={use('\u000A') ? local : null}>{`\u0009${name}`}</p>
{:else}
  <button onclick={() => { read(); use(/\u000D/.source); }}>{use('\u0000a \u00001')}</button>
{/if}
<p title={'\u000A'} data-b="{'\u000A'}">{'\u000A'}</p>
<p title={`\u0009${name}`} data-b="{`\u0009${name}`}">{`\u0009${name}`}</p>
<p title={/\u000D/.source} data-b="{/\u000D/.source}">{(/\u000D/.source)}</p>
<p title={'\u0000a \u00001'} data-b="{'\u0000a \u00001'}">{'\u0000a \u00001'}</p>
<p title={`${'\u000C'}`} data-b="{`${'\u000C'}`}">{`${'\u000C'}`}</p>
{#each [`${'\u000C'}`] as item (use(item, '\u000A'))}
  {item}
{/each}
{#key `\u0009${name}`}<i></i>{/key}
{#await Promise.resolve(/\u000D/.source) then result}{result}{/await}
{#snippet row(value: unknown, more = '\u0000a \u00001')}{value}{more}{/snippet}
{@render row(`${'\u000C'}`)}
{@html '\u000A'}
<p {...{ title: String(`\u0009${name}`) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
