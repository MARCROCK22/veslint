<script lang="ts">
export default { methods: { run() { let a = 1; a++; return a; } } };
</script>
<script setup lang="ts">
function run() { let a = 1; a++; return a; }
</script>
<template><p @click="() => { run(); run(); run(); }">x</p></template>
