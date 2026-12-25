<script lang="ts">
const values = [1, 2, 3];
values.splice(0, 0);
values.splice(0);
</script>
<script setup lang="ts">
const names = ['é', '😀'];
names.splice(1, 0);
names.splice(0, 1);
if (names) {
	names.splice(0, 0);
}
names.splice(names.length, 0, 'ñ');
</script>
<template>
  <p :title="names.splice(0, 1)">ñ {{ names.splice(0, 1) }}</p>
  <button @click="values.splice(0, 0); values.splice(0);">😀</button>
</template>
