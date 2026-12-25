<script lang="ts">
export default { name: 'some_name', data: () => ({ some_data: 1 }) };
</script>

<script setup lang="ts">
const some_name = 1, { some_other } = {} as any;
function some_function(some_param: number) { return some_param + some_other; }
</script>

<template>
	<p :some_name="some_name" @click="some_function(1)" ref="some_name">{{ some_name }} {{ some_global.some_prop }}</p>
	<p v-for="(some_item, some_index) in [1]" :key="some_index" @click="(some_event) => some_event">{{ { some_key: some_item } }}</p>
	<p #default="{ some_slot }" :a="{ some_slot }">{{ some_slot }}</p>
</template>
