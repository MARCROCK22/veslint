<script lang="ts">
console.log('first')
export default { methods: { run() { console.log('x'); } } };
</script>
<script setup lang="ts">
console.log('second');
[1].map(String);
console.log('last')
</script>
<template><p @click="console.log('x')">{{ console.warn('x') }}</p></template>
