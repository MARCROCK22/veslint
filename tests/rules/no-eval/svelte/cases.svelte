<script module lang="ts">
  export const before = eval('1');
</script>
<script lang="ts">
  /* global window */
  const indirect = eval;
  window.eval('1');
  function run() {
    return this.eval('1');
  }
</script>
<p title={eval('1')}>{indirect}{globalThis.eval('1')}{(0, eval)('1')}</p>
<button onclick={() => eval('1')} onfocus={eval} onblur={function () { this.eval('1'); }}>{run()}</button>
{#if eval('1')}<p>{window.window.eval}</p>{/if}
{#each eval('[]') as item}{item}{/each}
{@html eval('1')}
