<script lang="ts">
import { imported_name, used_component } from './module';
export default { name: 'some_name', components: { used_component }, data: () => ({ some_data: imported_name }) };
</script>

<script setup lang="ts">
import { setup_import, Setup_component } from './setup';
const some_name = 1, { some_other } = {} as any, { template_only } = {} as any;
const { some_prop } = defineProps<{ some_prop: string }>();
function some_function(some_param: number) { return some_param + some_other + some_global.some_property; }
some_global.some_property = undeclared_name;
</script>

<template>
	<Setup_component :some_name="some_name" @click="some_function(1)" ref="some_name">{{ some_name }} {{ some_global.some_prop }} {{ setup_import }}</Setup_component>
	<p v-for="(some_item, some_index) in [1]" :key="some_index" @click="(some_event) => some_event">{{ { some_key: some_item, template_only } }}</p>
	<p #default="{ some_slot }" :a="{ some_slot }">{{ some_slot }}</p>
</template>
