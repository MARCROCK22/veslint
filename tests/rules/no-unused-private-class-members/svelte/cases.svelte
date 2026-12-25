<script module lang="ts">
  export class Outer { #a = 1; }
</script>
<script lang="ts">
  class Inner {
    // of a
    #a = $state(1);
    #b = $state(2);
    get b() { return this.#b; }
    #write = $state(0);
    set write(value: number) { this.#write = value; }
  }
  const list = [new Inner()];
</script>
{#each list as item}
  <button onclick={() => { class T { #a = 1; #b = 1; m() { this.#b; } } new T(); }}>{item.b}</button>
{/each}
