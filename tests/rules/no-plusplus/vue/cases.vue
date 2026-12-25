<script setup lang="ts">
let count = 0;
count++;
function next() { return --count; }
</script>
<template><p @click="count++" :title="String(count--)">{{ next() }}</p></template>
