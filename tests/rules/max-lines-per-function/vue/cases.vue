<script lang="ts">
export default {
  methods: {
    run() {
      // c

      return 1;
    },
  },
};
</script>
<script setup lang="ts">
const run = () => {
  // c

  return 1;
};
</script>
<template><p @click="() => {
  run();
  run();
}">x</p></template>
