<script module lang="ts">
  export class Outer { method() {} uses() { return this; } }
</script>
<script lang="ts">
  class Inner { method() {} arrow = () => {}; static s() {} }
  const list = [new Inner()];
</script>
{#each list as item}
  <button onclick={() => { class T { method() {} uses() { return this; } } new T(); }}>{item}</button>
{/each}
{#snippet row(a: number)}{a}{class { method() {} }}{/snippet}
<p title={String(new (class { m() {} })())}>{this}</p>
