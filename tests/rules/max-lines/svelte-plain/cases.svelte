<!-- a comment of the markup -->
<script module lang="ts">
  // a comment

  /* before */ export const a = 1;
</script>
<script lang="ts">// at the tag
  let b = 1; /* after

  */
  // the last one
</script>

<!-- another
  one -->
<p title={
  // line
  String(b)
}>{/* in */ b}</p>

{#if a}
  {/* alone */ b}
  {
    /* two
    lines */
    b
  }
{/if}

<style>
  /* css */
  p { color: red }
</style>
