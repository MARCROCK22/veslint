<script lang="ts">
export let before: any = undefined;
</script>
<script setup lang="ts">
let a = undefined;
var b = undefined;
const c = undefined;
</script>
<template><p @click="() => { let d = undefined; }">{{ a }}{{ b }}{{ c }}</p></template>
