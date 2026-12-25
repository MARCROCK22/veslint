<script module lang="ts">
  // This is a long comment but
  // I do not like long lines
  export const a = 1;
</script>
<script lang="ts">
  // This is a long comment but
  // I do not like long lines
  const value: number = 1;
  /*
   * This is a long comment but
   * I do not like long lines
   */
  function f(a: number): number {
    // Keep the previous result
    // until the request completes.
    return a;
  }
  // This is the last comment of
  // the script
</script>
<!-- This is a long comment but
  I do not like long lines -->
<p>{
  // This is a long comment but
  // I do not like long lines

  f(value)
}</p>
<p title={
  /* This is a long comment but
     I do not like long lines */
  f(value)
}></p>
