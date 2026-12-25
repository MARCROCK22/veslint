<script module lang="ts">
  export class Outer { a() {} a() {} }
</script>
<script lang="ts">
  class Inner { a = 1; static a = 2; a = 3; }
  const list = [new Inner()];
</script>
{#each list as item}
  <button onclick={() => { class T { b() {} b() {} } new T(); }}>{item}</button>
{/each}
{#snippet row(a: number)}{a}{class { c() {} ['c']() {} }}{/snippet}
