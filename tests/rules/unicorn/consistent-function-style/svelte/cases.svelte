<script module lang="ts">
  export const named = () => 1;
  export function kept() { return 'ñ'; }
  [1].map(function (value) { return value + 1; });
</script>

<script lang="ts">
  function top() { return '😀'; }
  let changed = () => 1;
  changed = () => 2;
  const typed: () => number = function () { return 1; };
  const object = { a: function () { return 1; }, b: () => 2, c() { return 3; } };
  export function exported() { return object; }
  export let written = () => 1;
</script>

<p title={[1].map(function (value) { return value; }).join()}>ñ {[1].map(function (value) { return value; })}</p>
<button onclick={function () { top(); }}>😀 {typed() + changed() + written()}</button>
{#each [1].filter(function (value) { return value > 0; }) as item}{item}{/each}
{#if typed()}{@const inner = function () { return 1; }}{inner()}{/if}
{#snippet row(cell: number)}{[cell].map(function (value) { return value; })}{/snippet}
{@render row(1)}
