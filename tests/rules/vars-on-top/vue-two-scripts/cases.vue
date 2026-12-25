<script lang="ts">
export let first: any = 1;
var second = 2;
</script>
<script setup lang="ts">
let third = 3;
var fourth = 4;
second;
var fifth = 5;
</script>
<template><p @click="() => { let e = 1; var f = 2; }">{{ first }}{{ third }}{{ fourth }}{{ fifth }}</p></template>
