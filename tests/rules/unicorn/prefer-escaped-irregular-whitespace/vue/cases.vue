<script lang="ts">
export const inModule = ['a b', /a b/.source, '\ ', `a b`];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
defineProps<{ shown: boolean }>();
const all = ['a b', `　${name}`, /a b/.source, '\ ', `a b`];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = 'a b') {
  use('a b', `　${name}`, /a b/.source, '\ ', `a b`);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'a b'" @click="use(`　${name}`)">{{ /a b/.source }}</p>
  <p v-else :[`a${1}`]="'\ '" @click="() => { read(); use(`a b`); }">{{ use('a b') }}</p>
  <p :title="'a b'">{{ 'a b' }}</p>
  <p :title="`　${name}`">{{ `　${name}` }}</p>
  <p :title="/a b/.source">{{ /a b/.source }}</p>
  <p :title="'\ '">{{ '\ ' }}</p>
  <p :title="`a b`">{{ `a b` }}</p>
  <p v-for="item in [`　${name}`]" :key="String(item)" v-bind="{ a: /a b/.source }" :style="{ color: '\ ' }"></p>
  <slot v-slot="{ a = `a b` }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
