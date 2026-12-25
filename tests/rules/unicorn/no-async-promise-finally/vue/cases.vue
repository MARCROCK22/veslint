<template>
  <p @click="promise.finally(async () => {})">{{ promise.finally(clean) }}</p>
</template>

<script lang="ts">
declare const promise: Promise<number>;
declare const other: { finally(callback: () => void): void };
async function clean() {}
promise.finally(async () => {});
export default { name: 'cases' };
</script>

<script setup lang="ts">
const arrow = async () => {};
promise.finally(async () => {});
promise.finally(clean);
  promise.finally(arrow);
other.finally(async () => {});
</script>
