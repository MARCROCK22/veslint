<docs></docs>
<script lang="ts">
// a line that is longer than any of the ones around it, so that a column of theirs is in this line too, whatever it is // a line that is longer than any of the ones around it, so that a column of theirs is in this line too, whatever it is
const a = 1; // tslint:disable-line
// a line that is longer than any of the ones around it, so that a column of theirs is in this line too, whatever it is
  // tslint:disable-next-line
// a line that is longer than any of the ones around it, so that a column of theirs is in this line too, whatever it is
const b = 2; const c = 3; /* tslint:enable */
// a line that is longer than any of the ones around it, so that a column of theirs is in this line too, whatever it is
/* tslint:disable */
a + b + c;
export {};
</script>
