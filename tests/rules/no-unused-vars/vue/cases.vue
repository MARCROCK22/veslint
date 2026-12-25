<script lang="ts">
import { plainUnused, plainUsed } from './m';
const inPlain = 1;
export const exported = 1;
export default { name: 'A' };
</script>
<script setup lang="ts">
import Component from './C.vue';
import KebabCase from './K.vue';
import Unused from './U.vue';
import { helper, unusedHelper, type OnlyType } from './n';
const props = defineProps<{ a: number }>();
const emit = defineEmits<{ click: [] }>();
const count = 1;
const vFocus = {};
const vUnused = {};
let model = 1;
function handler(event: Event) {}
const { used, unused } = plainUsed;
type Inner = 1;
</script>
<template>
  <Component :a="count" @click="handler" v-focus />
  <kebab-case v-model="model" />
  <p v-for="(item, index) in [1]" :key="item">{{ helper(used as OnlyType) }}</p>
  <button v-slot="{ a, b }" @click="(event) => {}">{{ a }}{{ ((c) => 1)(1) }}</button>
</template>
