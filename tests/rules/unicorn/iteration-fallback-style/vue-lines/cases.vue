<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
declare const list: number[] | undefined;
  if (list) {
    for (const value of list) {
      console.log(value);
    }
  } for (const value of list ?? []) { console.log(value); }
if (list) {   for (const value of list) { console.log(value); }
}
export {};
</script>
