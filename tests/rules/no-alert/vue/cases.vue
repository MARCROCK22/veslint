<script lang="ts">
alert('x');
export default { methods: { run() { window.alert('x'); this.alert('x'); } } };
</script>
<script setup lang="ts">
const confirm = String;
confirm('x');
globalThis.confirm('x');
</script>
<template><p @click="alert('x')">{{ window.alert('x') }}</p></template>
