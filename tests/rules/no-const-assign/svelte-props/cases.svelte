<script lang="ts">
  const local = 1;
  const other = 2;
  export { local };
  // The prop's reference of `other` is the only one of its name here.
  export { other as elsewhere } from './a';
  export const constant = 3;
  constant = 4;
  local = 5;
</script>
<p>{local}{other}{constant}</p>
