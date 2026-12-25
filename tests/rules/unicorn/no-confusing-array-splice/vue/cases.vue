<script lang="ts">
const values = [1, 2, 3];
values.splice(1, 1, 4);
values.splice(-1, 0, 4);
</script>
<script setup lang="ts">
const names = ['é', '😀'];
names.splice(0, 1, 'ñ');
const copy = names.toSpliced(0, 1, 'ñ');
</script>
<template>
  <p :title="names.toSpliced(0, 1, 'a')">ñ {{ names.toSpliced(0, 1, 'a') }}</p>
  <button @click="names.splice(0, 1, 'a'); names.splice(-1, 0, 'b');">😀</button>
</template>
