<script lang="ts">
export const outer = () => Promise.reject(1);
</script>
<script setup lang="ts">
const value = new Promise((resolve, reject) => { resolve(1); reject('a'); });
</script>
<template><button @click="Promise.reject('b')" @keydown="() => new Promise((resolve, reject) => { reject(); })">{{ value }}{{ Promise.reject(1) }}</button></template>
