<script module lang="ts">
  export const shared = 1;
  export {};
</script>
<script lang="ts">
  // The statements of a script are in its SvelteScriptElement, not in the Program.
  import value from './a';
  export {};
</script>
<p>{value}</p>
