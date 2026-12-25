<script lang="ts">
declare const text: string;
export const inModule = [text.charAt(0) === 'ab', 'ab' !== text[0], text[0] === 'a', text.charAt(1) !== ''];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const other_: string = 'x', long = 'ab', list = ['ab'];
defineProps<{ shown: boolean }>();
const all = [text.charAt(0) === 'ab', 'ab' !== text[0], text.at(-1) == long, text[0] === 'a', list[0] === 'ab', text.charAt(1) !== ''];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = text.charAt(0) === 'ab') {
  use(text.charAt(0) === 'ab', 'ab' !== text[0], text.at(-1) == long, text[0] === 'a', list[0] === 'ab', text.charAt(1) !== '');
  return value;
}
</script>
<template>
  <p v-if="shown" :title="text.charAt(0) === 'ab'" @click="use('ab' !== text[0])">{{ text.at(-1) == long }}</p>
  <p v-else :[`a${1}`]="text[0] === 'a'" @click="() => { read(); use(list[0] === 'ab'); }">{{ use(text.charAt(1) !== '') }}</p>
  <p :title="text.charAt(0) === 'ab'">{{ text.charAt(0) === 'ab' }}</p>
  <p :title="'ab' !== text[0]">{{ 'ab' !== text[0] }}</p>
  <p :title="text.at(-1) == long">{{ text.at(-1) == long }}</p>
  <p :title="text[0] === 'a'">{{ text[0] === 'a' }}</p>
  <p :title="list[0] === 'ab'">{{ list[0] === 'ab' }}</p>
  <p :title="text.charAt(1) !== ''">{{ text.charAt(1) !== '' }}</p>
  <p v-for="item in [text.charAt(0) === 'ab']" :key="String(item)" v-bind="{ a: 'ab' !== text[0] }" :style="{ color: text.at(-1) == long }"></p>
  <slot v-slot="{ a = text[0] === 'a' }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
