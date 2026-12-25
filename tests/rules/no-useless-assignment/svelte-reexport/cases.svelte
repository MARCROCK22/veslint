<script lang="ts">
  // svelte-eslint-parser reads the names of an export from another module as props of this one.
  export { again, own as renamed } from './again';
  const again = 1;
  let own = 2;
  own = 3;
  let exported = 4;
  exported = 5;
  export { exported };
  let unused = 6;
  unused = 7;
</script>
<p>text</p>
