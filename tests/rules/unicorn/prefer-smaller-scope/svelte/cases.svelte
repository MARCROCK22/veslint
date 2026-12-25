<script module lang="ts">
  type InModule = 1;
  type Crossing = 1;
  export function useInModule(): any { return 1 as InModule; }
  type Exported = 1;
  function useExported() { return 1 as Exported; }
  export type { Exported };
</script>
<script lang="ts" generics="T extends Bound">
  type Bound = number;
  type Local = number;
  type Shown = number;
  type InHandler = number;
  type InEach = number;
  type InLine = {
    a: number;
  };
  let { list }: { list: T[] } = $props();
  function read(): any { return 1 as Local; }
  function cross() { return 1 as Crossing; }
  function both(value: any) {
    return value as Shown | Bound;
  }
  const top = 1;
  if (Math.random()) {
    both(top);
  }
  function inner() {
    let é;
    if (Math.random()) {
      é = read();
      return é;
    }
    const a = 1;
    if (Math.random()) {
      return a;
    }
  }
</script>
{#if list.length}
  <p>{(1 as Shown)}</p>
  <button onclick={() => {
    const a = 1;
    if (list.length) {
      both(a as InHandler);
    }
  }}>a</button>
  <button onclick={() => { if (list.length) { both({ a: 1 } as InLine); } }}>b</button>
{/if}
{#each list as item}
  {(item as InEach)}
  {inner()}
{/each}
