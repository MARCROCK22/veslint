<script lang="ts">
export const inModule = [0XaB, 1E3, 0xffn, 0B11, 0xAB, `${0Xab}`, -1.5E-3];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
defineProps<{ shown: boolean }>();
const all = [0XaB, 1E3, 0xffn, 0B11, 0xAB, `${0Xab}`, -1.5E-3];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = 0XaB) {
  use(0XaB, 1E3, 0xffn, 0B11, 0xAB, `${0Xab}`, -1.5E-3);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="0XaB" @click="use(1E3)">{{ 0xffn }}</p>
  <p v-else :[`a${1}`]="0B11" @click="() => { read(); use(0xAB); }">{{ use(`${0Xab}`) }}</p>
  <p v-if="shown" :title="-1.5E-3" @click="use(0XaB)">{{ 1E3 }}</p>
  <p v-else :[`a${1}`]="0xffn" @click="() => { read(); use(0B11); }">{{ use(0xAB) }}</p>
  <p :title="0XaB">{{ 0XaB }}</p>
  <p :title="1E3">{{ 1E3 }}</p>
  <p :title="0xffn">{{ 0xffn }}</p>
  <p :title="0B11">{{ 0B11 }}</p>
  <p :title="0xAB">{{ 0xAB }}</p>
  <p :title="`${0Xab}`">{{ `${0Xab}` }}</p>
  <p :title="-1.5E-3">{{ -1.5E-3 }}</p>
  <p v-for="item in [`${0Xab}`]" :key="String(item)" v-bind="{ a: -1.5E-3 }" :style="{ color: 0XaB }"></p>
  <slot v-slot="{ a = 1E3 }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
