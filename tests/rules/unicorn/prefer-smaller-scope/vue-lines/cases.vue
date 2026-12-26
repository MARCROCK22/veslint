<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
declare const some: boolean;
function f() {
  const value = 1;
  if (some) {     console.log(value);
  }
  let other = 2; if (some) { console.log(other); }
}
f();
export {};
</script>
