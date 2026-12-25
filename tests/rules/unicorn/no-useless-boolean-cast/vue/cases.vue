<script lang="ts">
export const rows = ['é'].filter(row => !!row);
</script>

<script setup lang="ts">
const props = defineProps<{ items: { name: string; label?: string }[] }>();
const some = props.items.some(item => Boolean(item.name));
const none = props.items.some(item => !!item.label);
const named = props.items.filter(/** @returns {boolean} */ item => Boolean(item.name === 'é'));
const documented = props.items.some(/** @returns {boolean} */ item => !!item.name);
</script>

<template>
	<p v-if="items.some(item => !!item.name)" :title="items.find(item => Boolean(item.name))">{{ some }}{{ none }}{{ named }}{{ documented }}</p>
</template>
