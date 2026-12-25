<script lang="ts">
var twice; var twice;
var Object;
export function outer() { var a; var a; }
</script>
<script setup lang="ts">
var twice;
function inner(a: number) { var a; { let b; var c; var c; } }
</script>
<template><button v-for="item in [1]" :key="item" @click="(a) => { var a; var b; var b; }">{{ inner(item) }}</button></template>
