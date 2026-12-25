<script module lang="ts">
  declare function errorsA(): Error[];
  function throwA(errors: Error[]) {
    if (errors.length > 0) { throw new Error('failed'); }
  }
</script>
<script lang="ts">
  declare function errorsB(): Error[];
  function throwB(errors: Error[]) {
    if (errors.length > 0) { throw new Error('failed'); }
  }
</script>
<button onclick={() => { const errors = errorsB(); if (errors.length > 0) { throw new Error('c'); } }}>a</button>
