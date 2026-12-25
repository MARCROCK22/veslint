<script lang="ts">
export default { methods: { async a() { return 1; }, b: async () => { await 1; } } };
</script>
<script setup lang="ts">
const load = async () => 1;
async function save() { load(); }
</script>
<template><button @click="async () => { load(); }" @keydown="async function () { await save(); }">{{ (async () => 1)() }}</button></template>
