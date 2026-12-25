<script lang="ts">
export default { name: String(String(String(String(1)))) };
</script>

<script setup lang="ts">
const f = (...values: unknown[]) => values;
const x = f(f(f(f(1))));
</script>

<template>
	<p :title="f(f(f(f(1))))" @click="f(f(f(f(1))))">{{ f(f(f(1))) }} {{ f(f(f(f(x)))) }}</p>
	<p v-for="y in f(f(f(f(1))))" :key="String(y)" @click="() => f(f(f(() => f(f(f(1))))))">{{ f(f(f(y))) | f(1) }}</p>
	<p #default="{ z = f(f(f(f(1)))) }" v-if="f(f(f(1)))">{{ z }}</p>
</template>
