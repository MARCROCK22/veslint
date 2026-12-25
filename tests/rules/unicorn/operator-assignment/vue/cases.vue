<script setup lang="ts">
let text = 'ñ';
let count = 0;
text = `${text}😀`;
count = count + 1;
</script>
<template><p @click="text = `${text}b`">{{ text }}{{ count }}</p></template>
