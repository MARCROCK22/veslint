<!-- a comment of the template -->
<script lang="ts">
// a comment

/* before */ export const a = 1;
</script>
<script setup lang="ts">// at the tag
const b = 1; /* after

*/
// the last one </script>

<template>
  <!-- another
  one -->
  <p>{{ /* in */ b }}</p>

  <i :title="
    // line
    b
  ">x</i>
</template>

<style>
/* css */
p { color: red }
</style>
