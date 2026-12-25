<script module lang="ts">
  declare function f(...values: unknown[]): number;
  declare const a: boolean;
  if (a) {
    throw new Error('ñ');
  } else {
    f();
  }
  function first() {
    if (a) {
      return 1;
    } else {
      f('😀');
    }
  }
</script>

<script lang="ts">
  const value = f();
  function second() {
    if (value) {
      return 1;
    } else {
      // comment
      f();
    }
  }
  if (value) {
    process.exit(1);
  } else {
    f();
  }
</script>

<p title={(() => { if (value) { return 'ñ'; } else { return '😀'; } })()}>ñ {second()}</p>
<button onclick={() => { if (value) { return; } else { f(); } }}>😀</button>
{#if value}<i>a</i>{:else}<i>b</i>{/if}
{#each [1, 2] as item}{(() => { if (item) return 1; else return 2; })()}{/each}
