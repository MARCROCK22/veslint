<script lang="ts">
export const inModule = ['\u00A9', /\u00A9/u.source, /\u00A9/.source, '\uD83D'];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
defineProps<{ shown: boolean }>();
const all = ['\u00A9', `\xA9 ${name}\uD83D\uDE00`, /\u00A9/u.source, /\u00A9/.source, '\uD83D'];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = '\u00A9') {
  use('\u00A9', `\xA9 ${name}\uD83D\uDE00`, /\u00A9/u.source, /\u00A9/.source, '\uD83D');
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'\u00A9'" @click="use(`\xA9 ${name}\uD83D\uDE00`)">{{ /\u00A9/u.source }}</p>
  <p v-else :[`a${1}`]="/\u00A9/.source" @click="() => { read(); use('\uD83D'); }">{{ use('\u00A9') }}</p>
  <p :title="'\u00A9'">{{ '\u00A9' }}</p>
  <p :title="`\xA9 ${name}\uD83D\uDE00`">{{ `\xA9 ${name}\uD83D\uDE00` }}</p>
  <p :title="/\u00A9/u.source">{{ /\u00A9/u.source }}</p>
  <p :title="/\u00A9/.source">{{ /\u00A9/.source }}</p>
  <p :title="'\uD83D'">{{ '\uD83D' }}</p>
  <p v-for="item in [`\xA9 ${name}\uD83D\uDE00`]" :key="String(item)" v-bind="{ a: /\u00A9/u.source }" :style="{ color: /\u00A9/.source }"></p>
  <slot v-slot="{ a = '\uD83D' }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
