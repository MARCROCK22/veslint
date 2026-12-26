<docs>  </docs>
<script lang="ts">
const a = (b => (b ? 1 : 2))(true); const c = (() => ({ a }))();
const d = (() => (
  c))();
d;
export {};
</script>
