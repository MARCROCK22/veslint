<script module lang="ts">
  export const inModule = ['   ', `    `, '\t\t\t', [`   `], '  '];
</script>
<script lang="ts">
  const name = 'x';
  function tag(strings: TemplateStringsArray) { return strings.join(''); }
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['   ', `    `, '\t\t\t', name + '   ', [`   `], tag`   `, '  ']);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = '   ') {
    use('   ', `    `, '\t\t\t', name + '   ', [`   `], tag`   `, '  ');
    return value;
  }
</script>

{#if shown && use('   ')}
  {@const local = `    `}
  <p title={'\t\t\t'} data-a="a {name + '   '} b" class:on={use([`   `])} style:color={use(tag`   `) ? local : null}>{'  '}</p>
{:else}
  <button onclick={() => { read(); use('   '); }}>{use(`    `)}</button>
{/if}
{#if shown && use('\t\t\t')}
  {@const local = name + '   '}
  <p title={[`   `]} data-a="a {tag`   `} b" class:on={use('  ')} style:color={use('   ') ? local : null}>{`    `}</p>
{:else}
  <button onclick={() => { read(); use('\t\t\t'); }}>{use(name + '   ')}</button>
{/if}
<p title={'   '} data-b="{'   '}">{'   '}</p>
<p title={`    `} data-b="{`    `}">{`    `}</p>
<p title={'\t\t\t'} data-b="{'\t\t\t'}">{'\t\t\t'}</p>
<p title={name + '   '} data-b="{name + '   '}">{name + '   '}</p>
<p title={[`   `]} data-b="{[`   `]}">{[`   `]}</p>
<p title={tag`   `} data-b="{tag`   `}">{tag`   `}</p>
<p title={'  '} data-b="{'  '}">{'  '}</p>
{#each [[`   `]] as item (use(item, tag`   `))}
  {item}
{/each}
{#key '  '}<i></i>{/key}
{#await Promise.resolve('   ') then result}{result}{/await}
{#snippet row(value: unknown, more = `    `)}{value}{more}{/snippet}
{@render row('\t\t\t')}
{@html name + '   '}
<p {...{ title: String([`   `]) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>
