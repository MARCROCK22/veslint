<script lang="ts">
export const inModule = [12345, 0xABCDEF, 1234567.1234567, 1_2345n, 0b10101, 1_234, -123456, `${123456}`];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
defineProps<{ shown: boolean }>();
const all = [12345, 0xABCDEF, 1234567.1234567, 1_2345n, 0b10101, 1_234, -123456, `${123456}`];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = 12345) {
  use(12345, 0xABCDEF, 1234567.1234567, 1_2345n, 0b10101, 1_234, -123456, `${123456}`);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="12345" @click="use(0xABCDEF)">{{ 1234567.1234567 }}</p>
  <p v-else :[`a${1}`]="1_2345n" @click="() => { read(); use(0b10101); }">{{ use(1_234) }}</p>
  <p v-if="shown" :title="-123456" @click="use(`${123456}`)">{{ 12345 }}</p>
  <p v-else :[`a${1}`]="0xABCDEF" @click="() => { read(); use(1234567.1234567); }">{{ use(1_2345n) }}</p>
  <p :title="12345">{{ 12345 }}</p>
  <p :title="0xABCDEF">{{ 0xABCDEF }}</p>
  <p :title="1234567.1234567">{{ 1234567.1234567 }}</p>
  <p :title="1_2345n">{{ 1_2345n }}</p>
  <p :title="0b10101">{{ 0b10101 }}</p>
  <p :title="1_234">{{ 1_234 }}</p>
  <p :title="-123456">{{ -123456 }}</p>
  <p :title="`${123456}`">{{ `${123456}` }}</p>
  <p v-for="item in [0b10101]" :key="String(item)" v-bind="{ a: 1_234 }" :style="{ color: -123456 }"></p>
  <slot v-slot="{ a = `${123456}` }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
