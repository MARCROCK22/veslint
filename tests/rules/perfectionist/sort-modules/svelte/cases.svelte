<script module lang="ts">
  // Each script is a module block of its own: svelte-eslint-parser has a SvelteScriptElement for it.
  export interface Zed {}
  interface Beta {}
  interface Alpha {}
  function moduleB() {}
  function moduleA() {}
</script>

<script lang="ts">
  type T2 = 1;
  type T1 = 2;
  let count = 0;
  function b() { count++; }
  function a() { b(); }
  class D extends C {}
  class C {}
  namespace N {
    export type Y = 1;
    export type X = 2;
  }
</script>

<button onclick={a}>{count}</button>
{#if count}<p>{new D()}</p>{/if}
