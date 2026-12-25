<script lang="ts">
export const first = !('é'.length === 1)
</script>
<script setup lang="ts">
const props = defineProps<{ value: string }>();
!(props.value === 'é')
</script>
<template>
	<p v-if="!(value === 'x')">{{ !(value === 'y') }}</p>
</template>
