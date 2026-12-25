<script module lang="ts">
  export const first = () => { return 'ñ'; };
  export const second = () => ({
    a: 1,
  });
</script>

<script lang="ts">
  const third = (value: number) => value
    + 1;
  const fourth = () =>
    third(1)
      + 2;
  const fifth = () => { return { a: '😀' }; };
</script>

<p title={[1].map(value => { return value; }).join()}>ñ {[1].map(value => { return value; })}</p>
<button onclick={() => { return fifth(); }}>😀 {fourth()}</button>
<button onclick={() => third(1)
    + third(2)}>{[1].map(value => ({
      value,
    })).length}</button>
{#each [1].filter(value => { return value > 0; }) as item}{item}{/each}
{#if second()}{@const inner = () => { return 1; }}{inner()}{/if}
