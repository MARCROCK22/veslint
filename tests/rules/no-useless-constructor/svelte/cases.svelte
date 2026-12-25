<script module lang="ts">
  export class Outer { constructor() {} }
</script>
<script lang="ts">
  class Inner extends Outer { constructor(...args: []) { super(...args); } }
  const list = [new Inner()];
</script>
{#each list as item}
  <button onclick={() => { class T { x = 1
    constructor() {}
    [0]() {} } new T(); }}>{item}</button>
{/each}
