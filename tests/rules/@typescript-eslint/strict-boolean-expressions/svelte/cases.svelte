<script lang="ts">
  // The statements of a script are in its SvelteScriptElement, not in the Program.
  declare const value: any;
  declare function f(): void
  f()
  value && f()
  value ? f() : f()
  function g() {
    f()
    value && f()
    value ? f() : f()
  }
</script>
<button onclick={g}>a</button>
