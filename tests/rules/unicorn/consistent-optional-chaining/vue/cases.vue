<script lang="ts">
const shared = { b: 'é' } as { b?: string; c?: string } | undefined;
export const first = 'é' + String(shared?.b && shared?.c)
</script>
<script setup lang="ts">
const props = defineProps<{ a?: { b?: string; c?: string } }>();
const text = props.a?.b && props.a?.c
const other = props.a?.b || props.a!.c;
const computed = shared?.b && shared?.['c'];
</script>
<template>
	<p v-if="a?.b && a?.c" :title="a?.b && a?.c">{{ a?.b && a?.c }}{{ text }}{{ other }}{{ computed }}</p>
</template>
