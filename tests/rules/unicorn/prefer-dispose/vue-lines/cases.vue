<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
declare function open(): Disposable & { close(): void };
async function f() {
  const file = open();
  try {     console.log(file);
  } finally {
    file[Symbol.dispose]();
  }
}
f();
export {};
</script>
