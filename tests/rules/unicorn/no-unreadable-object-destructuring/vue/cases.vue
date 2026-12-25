<script lang="ts">
const all: any = {};
const { a: [first] } = all;
export default { name: 'Cases', first };
</script>
<script setup lang="ts">
const props = defineProps<{ list: any[]; name: string }>();
const object: any = {};
const { [props.name]: a } = object;
const { [props.name]: b, ...rest } = object;
({ a: object.b } = object);
</script>
<template>
  <p v-for="{ c: [d], e: { f: { g } } } of list" :key="d" @click="({ a: object.b } = object)">{{ d }}{{ g }}{{ a }}{{ b }}{{ rest }}</p>
  <slot v-slot="{ h: [i], [name]: j }">{{ i }}{{ j }}</slot>
</template>
