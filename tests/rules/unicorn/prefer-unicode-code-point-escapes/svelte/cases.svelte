<script module lang="ts">
  export const inModule = ['\u00A9', /\u00A9/u.source, /\u00A9/.source, '\uD83D'];
</script>
<script lang="ts">
  const name = 'x';
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['\u00A9', `\xA9 ${name}\uD83D\uDE00`, /\u00A9/u.source, /\u00A9/.source, '\uD83D']);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = '\u00A9') {
    use('\u00A9', `\xA9 ${name}\uD83D\uDE00`, /\u00A9/u.source, /\u00A9/.source, '\uD83D');
    return value;
  }
</script>

{#if shown && use('\u00A9')}
  {@const local = `\xA9 ${name}\uD83D\uDE00`}
  <p title={/\u00A9/u.source} data-a="a {/\u00A9/.source} b" class:on={use('\uD83D')} style:color={use('\u00A9') ? local : null}>{`\xA9 ${name}\uD83D\uDE00`}</p>
{:else}
  <button onclick={() => { read(); use(/\u00A9/u.source); }}>{use(/\u00A9/.source)}</button>
{/if}
<p title={'\u00A9'} data-b="{'\u00A9'}">{'\u00A9'}</p>
<p title={`\xA9 ${name}\uD83D\uDE00`} data-b="{`\xA9 ${name}\uD83D\uDE00`}">{`\xA9 ${name}\uD83D\uDE00`}</p>
<p title={/\u00A9/u.source} data-b="{/\u00A9/u.source}">{(/\u00A9/u.source)}</p>
<p title={/\u00A9/.source} data-b="{/\u00A9/.source}">{(/\u00A9/.source)}</p>
<p title={'\uD83D'} data-b="{'\uD83D'}">{'\uD83D'}</p>
{#each ['\uD83D'] as item (use(item, '\u00A9'))}
  {item}
{/each}
{#key `\xA9 ${name}\uD83D\uDE00`}<i></i>{/key}
{#await Promise.resolve(/\u00A9/u.source) then result}{result}{/await}
{#snippet row(value: unknown, more = /\u00A9/.source)}{value}{more}{/snippet}
{@render row('\uD83D')}
{@html '\u00A9'}
<p {...{ title: String(`\xA9 ${name}\uD83D\uDE00`) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
