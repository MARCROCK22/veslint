<script module lang="ts">
  import {default as first} from './first';
  const second = first;
</script>
<script lang="ts">
  export {second as default};
</script>
