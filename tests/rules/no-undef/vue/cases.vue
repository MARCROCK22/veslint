<script lang="ts">
export const before = missing;
</script>
<script setup lang="ts" generic="T extends MissingType">
import Child from './Child.vue';
/* global fromComment */
const props = defineProps<{ a: string; b: Missing; c: T }>();
const emit = defineEmits(['x']);
defineExpose({ missing });
defineOptions({});
const slots = defineSlots<{}>();
const model = defineModel<string>();
const defaults = withDefaults(props, {});
fromComment;
$ref(1);
missing;
ref(1);
useSlots();
</script>
<template>
  <Child :a="missing" @click="missing2 = 1" v-for="item in missing3">{{ item }}{{ $attrs }}{{ window }}{{ before }}</Child>
  <Unknown />{{ emit }}{{ slots }}{{ model }}{{ defaults }}
</template>
