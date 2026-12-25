<script lang="ts">
  // The statements of a script are in its SvelteScriptElement, not in the Program.
  function f(a: string): void;
  function f(a: number): void;
  function f(a: unknown) {}
  interface I {
    m(a: string): void;
    m(a: number): void;
  }
  declare namespace N {
    function h(a: string): void;
    function h(a: number): void;
  }
  let value: I | undefined;
</script>
<p>{f(value)}{f(N)}</p>
