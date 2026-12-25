<script module lang="ts">
  // TODO [>=1]: a
  export const a = 1;
</script>
<script lang="ts">
  /*
   * TODO [>=1]: a
   * TODO [+a-dep]: b
   */
  const value: number = 1;
</script>
<!-- TODO [>=1]: a -->
<p title={/* TODO [>=1]: a */ value}>{/* TODO [>=1]: b */ value}</p>
{#if /* TODO [>=1]: c */ value}{value}{/if}
<style>
  /* TODO [>=1]: a */
</style>
