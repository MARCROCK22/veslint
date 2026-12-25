<script lang="ts">
export const inModule = ['\u000A', /\u000D/.source, '\u0000a \u00001', `${'\u000C'}`];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
defineProps<{ shown: boolean }>();
const all = ['\u000A', `\u0009${name}`, /\u000D/.source, '\u0000a \u00001', `${'\u000C'}`];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = '\u000A') {
  use('\u000A', `\u0009${name}`, /\u000D/.source, '\u0000a \u00001', `${'\u000C'}`);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'\u000A'" @click="use(`\u0009${name}`)">{{ /\u000D/.source }}</p>
  <p v-else :[`a${1}`]="'\u0000a \u00001'" @click="() => { read(); use(`${'\u000C'}`); }">{{ use('\u000A') }}</p>
  <p :title="'\u000A'">{{ '\u000A' }}</p>
  <p :title="`\u0009${name}`">{{ `\u0009${name}` }}</p>
  <p :title="/\u000D/.source">{{ /\u000D/.source }}</p>
  <p :title="'\u0000a \u00001'">{{ '\u0000a \u00001' }}</p>
  <p :title="`${'\u000C'}`">{{ `${'\u000C'}` }}</p>
  <p v-for="item in [`\u0009${name}`]" :key="String(item)" v-bind="{ a: /\u000D/.source }" :style="{ color: '\u0000a \u00001' }"></p>
  <slot v-slot="{ a = `${'\u000C'}` }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
