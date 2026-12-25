<docs>  </docs>
<script lang="ts">
function f(a: number) {
  const b = a;
  return b;
}
function g(a: number) {   const b = a + 1000;
  if (b) {
    f(b);
  }
  return b;
}
export {};
</script>
