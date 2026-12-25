<!-- This is a long comment but
  I do not like long lines -->
<script lang="ts">
// This is a long comment but
// I do not like long lines
export default {};
</script>
<script setup lang="ts">
// This is a long comment but
// I do not like long lines
const value: number = 1;
/*
 * This is a long comment but
 * I do not like long lines
 */
// This is the last comment of
// the script
</script>

<template>
  <!-- This is a long comment but
    I do not like long lines -->
  <p>{{
    // This is a long comment but
    // I do not like long lines

    value
  }}</p>
  <p :title="/* This is a long comment but
    I do not like long lines */ value"></p>
</template>
