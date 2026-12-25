<script module lang="ts">
  export const inModule = ['no', 'wait...', 'Unicorn', `no ${'no'}`];
</script>
<script lang="ts">
  const name = 'x';
  function tag(strings: TemplateStringsArray, ...values: unknown[]) { return strings.join(String(values)); }
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['no', 'wait...', `a -> ${name}`, 'Unicorn', `no ${'no'}`, tag`no ${name}no`]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = 'no') {
    use('no', 'wait...', `a -> ${name}`, 'Unicorn', `no ${'no'}`, tag`no ${name}no`);
    return value;
  }
</script>

{#if shown && use('no')}
  {@const local = 'wait...'}
  <p title={`a -> ${name}`} data-a="a {'Unicorn'} b" class:on={use(`no ${'no'}`)} style:color={use(tag`no ${name}no`) ? local : null}>{'no'}</p>
{:else}
  <button onclick={() => { read(); use('wait...'); }}>{use(`a -> ${name}`)}</button>
{/if}
<p title={'no'} data-b="{'no'}">{'no'}</p>
<p title={'wait...'} data-b="{'wait...'}">{'wait...'}</p>
<p title={`a -> ${name}`} data-b="{`a -> ${name}`}">{`a -> ${name}`}</p>
<p title={'Unicorn'} data-b="{'Unicorn'}">{'Unicorn'}</p>
<p title={`no ${'no'}`} data-b="{`no ${'no'}`}">{`no ${'no'}`}</p>
<p title={tag`no ${name}no`} data-b="{tag`no ${name}no`}">{tag`no ${name}no`}</p>
{#each ['Unicorn'] as item (use(item, `no ${'no'}`))}
  {item}
{/each}
{#key tag`no ${name}no`}<i></i>{/key}
{#await Promise.resolve('no') then result}{result}{/await}
{#snippet row(value: unknown, more = 'wait...')}{value}{more}{/snippet}
{@render row(`a -> ${name}`)}
{@html 'Unicorn'}
<p {...{ title: String(`no ${'no'}`) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
