<script module lang="ts">
  /**
   * One.
   */
  export const a = 1;
</script>
<script lang="ts">
  /**
   * One.
   */
  const value: number = 1;
</script>
<!--
 * One.
 -->
<p>{
  /**
   * One.
   */
  value
}</p>
{#if value}
  {@const b =
    /**
     * One.
     */
    value}
  {b}
{/if}
<style>
  /**
   * One.
   */
</style>
