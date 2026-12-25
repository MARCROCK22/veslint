<docs>  </docs>
<script lang="ts">
declare const a: { b: { c: number } | null } | null;
a && a.b && a.b.c;
  a &&     a.b;
if (a !== null &&
  a.b !== null) { a; }
export {};
</script>
