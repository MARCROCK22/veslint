<script module lang="ts">
  const strings: string[] = ['a'];
  const mapped = strings.flatMap(value => [value]);
  const kept = new Set([1]).values().flatMap(value => [value]);
</script>

<script lang="ts">
  const other = strings.filter(Boolean).flatMap(value => [{ value, é: '😀' }]);
  const wrapped = strings.flatMap((value, index) => [value + index]);
  function create() {
    return strings.flatMap(() => {return[1];});
  }
</script>

<p title={strings.filter(value => value).flatMap(value => [value])}>ñ {strings.filter(value => value).flatMap(value => [value])}</p>
<button onclick={() => { strings.push(...strings.flatMap((value, index) => [value + index])); }}>😀</button>
{#if strings.filter(value => value).flatMap(value => [value])}<i>{strings.filter(value => value).flatMap(value => [value])}</i>{/if}
{#each strings.flatMap((value, index) => [{ value, index }]) as item}{item.value}{/each}
{#if strings}{@const inner = strings.flatMap(value => [value])}{inner}{/if}
