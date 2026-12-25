<script module lang="ts">
  /* First. */
  /* Second. */
  export const a = 1;
  /* Last of the first script. */
</script>
<script lang="ts">
  /* First of the second script. */
  /* Second. */
  const value: number = 1;
</script>
<!-- 🦄 /* Keep. */ -->
<p>{
  /* First. */
  /* Second. */
  value
}</p>
<p title={
  /* First. */
  /* Second. */
  value
}></p>
<style>
  /* First. */
  /* Second. */
</style>
