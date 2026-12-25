<script lang="ts">
export default { methods: { a() {}, b: () => {}, async c() {} } };
</script>
<script setup lang="ts">
const noop = () => {};
function named() {}
</script>
<template>
  <button @click="() => {}" @keydown="function () {}" @keyup="noop(); named()" :title="(() => {}) as any">{{ (() => {})() }}</button>
  <ul><li v-for="item in [() => {}]" :key="String(item)">{{ item }}</li></ul>
</template>
