<script lang="ts">
declare const text: string;
export const inModule = ['0'.repeat(5 - text.length) + text, `${'0'.repeat(5 - text.length)}${text}`, 'ab'.repeat(5 - text.length) + text, '0'.repeat(Math.max(0, 5 - text.length)) + text];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const other_: string = 'x', width = 5, other = 'y';
defineProps<{ shown: boolean }>();
const all = ['0'.repeat(5 - text.length) + text, text + ' '.repeat(width - text.length), `${'0'.repeat(5 - text.length)}${text}`, '0'.repeat(5 - text.length) + text + other, 'ab'.repeat(5 - text.length) + text, '0'.repeat(Math.max(0, 5 - text.length)) + text];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = '0'.repeat(5 - text.length) + text) {
  use('0'.repeat(5 - text.length) + text, text + ' '.repeat(width - text.length), `${'0'.repeat(5 - text.length)}${text}`, '0'.repeat(5 - text.length) + text + other, 'ab'.repeat(5 - text.length) + text, '0'.repeat(Math.max(0, 5 - text.length)) + text);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'0'.repeat(5 - text.length) + text" @click="use(text + ' '.repeat(width - text.length))">{{ `${'0'.repeat(5 - text.length)}${text}` }}</p>
  <p v-else :[`a${1}`]="'0'.repeat(5 - text.length) + text + other" @click="() => { read(); use('ab'.repeat(5 - text.length) + text); }">{{ use('0'.repeat(Math.max(0, 5 - text.length)) + text) }}</p>
  <p :title="'0'.repeat(5 - text.length) + text">{{ '0'.repeat(5 - text.length) + text }}</p>
  <p :title="text + ' '.repeat(width - text.length)">{{ text + ' '.repeat(width - text.length) }}</p>
  <p :title="`${'0'.repeat(5 - text.length)}${text}`">{{ `${'0'.repeat(5 - text.length)}${text}` }}</p>
  <p :title="'0'.repeat(5 - text.length) + text + other">{{ '0'.repeat(5 - text.length) + text + other }}</p>
  <p :title="'ab'.repeat(5 - text.length) + text">{{ 'ab'.repeat(5 - text.length) + text }}</p>
  <p :title="'0'.repeat(Math.max(0, 5 - text.length)) + text">{{ '0'.repeat(Math.max(0, 5 - text.length)) + text }}</p>
  <p v-for="item in ['0'.repeat(5 - text.length) + text]" :key="String(item)" v-bind="{ a: text + ' '.repeat(width - text.length) }" :style="{ color: `${'0'.repeat(5 - text.length)}${text}` }"></p>
  <slot v-slot="{ a = '0'.repeat(5 - text.length) + text + other }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
