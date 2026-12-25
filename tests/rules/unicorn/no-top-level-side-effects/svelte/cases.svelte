<script module lang="ts">
  export const a = 1;
  globalThis.a = 1;
</script>
<script lang="ts">
  globalThis.b = 1;
</script>
<p>{a}</p>
