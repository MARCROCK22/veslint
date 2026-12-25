<script module lang="ts">
  export const inModule = ['a b', /a b/.source, '\ ', `a b`];
</script>
<script lang="ts">
  const name = 'x';
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['a b', `　${name}`, /a b/.source, '\ ', `a b`]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = 'a b') {
    use('a b', `　${name}`, /a b/.source, '\ ', `a b`);
    return value;
  }
</script>

{#if shown && use('a b')}
  {@const local = `　${name}`}
  <p title={/a b/.source} data-a="a {'\ '} b" class:on={use(`a b`)} style:color={use('a b') ? local : null}>{`　${name}`}</p>
{:else}
  <button onclick={() => { read(); use(/a b/.source); }}>{use('\ ')}</button>
{/if}
<p title={'a b'} data-b="{'a b'}">{'a b'}</p>
<p title={`　${name}`} data-b="{`　${name}`}">{`　${name}`}</p>
<p title={/a b/.source} data-b="{/a b/.source}">{(/a b/.source)}</p>
<p title={'\ '} data-b="{'\ '}">{'\ '}</p>
<p title={`a b`} data-b="{`a b`}">{`a b`}</p>
{#each [`a b`] as item (use(item, 'a b'))}
  {item}
{/each}
{#key `　${name}`}<i></i>{/key}
{#await Promise.resolve(/a b/.source) then result}{result}{/await}
{#snippet row(value: unknown, more = '\ ')}{value}{more}{/snippet}
{@render row(`a b`)}
{@html 'a b'}
<p {...{ title: String(`　${name}`) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
