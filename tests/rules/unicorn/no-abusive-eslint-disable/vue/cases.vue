<!-- eslint-disable -->
<script lang="ts">
export const first = 1; // eslint-disable-line
/* eslint-disable-next-line */
export default {};
</script>
<script setup lang="ts">
	// eslint-disable-next-line
const value: number = 1;
const other: number = 1; // eslint-disable-line no-eval
</script>
<template>
  <!-- eslint-disable-next-line -->
  <p :title="/* eslint-disable-line */ value">{{ other /* eslint-disable-line */ }}</p>
</template>
<style>
/* eslint-disable-next-line */
</style>
