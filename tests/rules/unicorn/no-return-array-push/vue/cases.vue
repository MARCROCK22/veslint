<script lang="ts">
const values = [1, 2, 3];
function add() {
	return values.push(1);
}

export const router = {push(value: string) {}};
export const routed = router.push('/');
</script>
<script setup lang="ts">
const names = ['é', '😀'];
const length = names.push('ñ');
names.push('a');
</script>
<template>
  <p :title="names.push('b')">ñ {{ names.push('b') }}</p>
  <button @click="const add = () => { return names.push('a'); }; add();">😀</button>
</template>
