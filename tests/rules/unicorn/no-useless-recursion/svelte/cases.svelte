<script module lang="ts">
  export function outer(n: number): number { return outer(n - 1); }
</script>

<script lang="ts">
  function down(n: number): number { const text = 'ñ 😀'; if (n) { return down(n - text.length); } return 0; }
</script>

<button onclick={function again(): void { return again(); }}>😀 {down(1)}</button>
{#if (function deep(): boolean { return deep(); })()}ñ{/if}
