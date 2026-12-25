<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
declare function load(): Promise<number>;
  load().then(value => {
    console.log(value);
  }); load().then(value => { console.log(value); });
    load().then(value =>
      console.log(value));
export {};
</script>
