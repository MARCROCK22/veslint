<script module lang="ts">
  export const inModule = ['a' + 'b', 'a' + ('b' as string), '$' + '{a}'];
</script>
<script lang="ts">
  const name = 'x';
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['a' + 'b', name + 'a' + `b`, `${name}` + 'c', ('a' + 'b') + name, 'a' + name, 'a' + ('b' as string), '$' + '{a}']);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = 'a' + 'b') {
    use('a' + 'b', name + 'a' + `b`, `${name}` + 'c', ('a' + 'b') + name, 'a' + name, 'a' + ('b' as string), '$' + '{a}');
    return value;
  }
</script>

{#if shown && use('a' + 'b')}
  {@const local = name + 'a' + `b`}
  <p title={`${name}` + 'c'} data-a="a {('a' + 'b') + name} b" class:on={use('a' + name)} style:color={use('a' + ('b' as string)) ? local : null}>{'$' + '{a}'}</p>
{:else}
  <button onclick={() => { read(); use('a' + 'b'); }}>{use(name + 'a' + `b`)}</button>
{/if}
{#if shown && use(`${name}` + 'c')}
  {@const local = ('a' + 'b') + name}
  <p title={'a' + name} data-a="a {'a' + ('b' as string)} b" class:on={use('$' + '{a}')} style:color={use('a' + 'b') ? local : null}>{name + 'a' + `b`}</p>
{:else}
  <button onclick={() => { read(); use(`${name}` + 'c'); }}>{use(('a' + 'b') + name)}</button>
{/if}
<p title={'a' + 'b'} data-b="{'a' + 'b'}">{'a' + 'b'}</p>
<p title={name + 'a' + `b`} data-b="{name + 'a' + `b`}">{name + 'a' + `b`}</p>
<p title={`${name}` + 'c'} data-b="{`${name}` + 'c'}">{`${name}` + 'c'}</p>
<p title={('a' + 'b') + name} data-b="{('a' + 'b') + name}">{('a' + 'b') + name}</p>
<p title={'a' + name} data-b="{'a' + name}">{'a' + name}</p>
<p title={'a' + ('b' as string)} data-b="{'a' + ('b' as string)}">{'a' + ('b' as string)}</p>
<p title={'$' + '{a}'} data-b="{'$' + '{a}'}">{'$' + '{a}'}</p>
{#each ['a' + name] as item (use(item, 'a' + ('b' as string)))}
  {item}
{/each}
{#key '$' + '{a}'}<i></i>{/key}
{#await Promise.resolve('a' + 'b') then result}{result}{/await}
{#snippet row(value: unknown, more = name + 'a' + `b`)}{value}{more}{/snippet}
{@render row(`${name}` + 'c')}
{@html ('a' + 'b') + name}
<p {...{ title: String('a' + name) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
