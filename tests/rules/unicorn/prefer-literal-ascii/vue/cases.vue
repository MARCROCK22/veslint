<script lang="ts">
export const inModule = ['\x41', '\u{44}\x5c', /\x41/.source, '\x27', `\x60`];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
defineProps<{ shown: boolean }>();
const all = ['\x41', `\x42 ${name}\u0043`, '\u{44}\x5c', /\x41/.source, '\x27', `\x60`];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = '\x41') {
  use('\x41', `\x42 ${name}\u0043`, '\u{44}\x5c', /\x41/.source, '\x27', `\x60`);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'\x41'" @click="use(`\x42 ${name}\u0043`)">{{ '\u{44}\x5c' }}</p>
  <p v-else :[`a${1}`]="/\x41/.source" @click="() => { read(); use('\x27'); }">{{ use(`\x60`) }}</p>
  <p :title="'\x41'">{{ '\x41' }}</p>
  <p :title="`\x42 ${name}\u0043`">{{ `\x42 ${name}\u0043` }}</p>
  <p :title="'\u{44}\x5c'">{{ '\u{44}\x5c' }}</p>
  <p :title="/\x41/.source">{{ /\x41/.source }}</p>
  <p :title="'\x27'">{{ '\x27' }}</p>
  <p :title="`\x60`">{{ `\x60` }}</p>
  <p v-for="item in ['\x41']" :key="String(item)" v-bind="{ a: `\x42 ${name}\u0043` }" :style="{ color: '\u{44}\x5c' }"></p>
  <slot v-slot="{ a = /\x41/.source }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
