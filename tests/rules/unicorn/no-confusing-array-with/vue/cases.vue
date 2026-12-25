<script lang="ts">
const values = [1, 2, 3];
const last = values.with(-1, 4);
</script>
<script setup lang="ts">
const names = ['é', '😀'];
const other = names.with(names.length, 'ñ');
</script>
<template>
  <p :title="names.with(-1, 'a')">ñ {{ names.with(-1, 'a') }}</p>
  <button @click="names.with(-1, 'a');">😀</button>
</template>
