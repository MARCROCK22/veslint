<script lang="ts">
declare const text: string;
export const inModule = [text.trim().startsWith('a'), text.trim().startsWith(' a'), text.trimStart().startsWith('a'), text.trim().split(/\s+/), text.trim().length, text.trim() === '', text.trim().trimEnd()];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const other_: string = 'x', search = 'a', number = 1;
defineProps<{ shown: boolean }>();
const all = [text.trim().startsWith('a'), text.trim().endsWith(search), text.trim().startsWith(' a'), text.trimStart().startsWith('a'), text.trim().split(/\s+/), text.trim().length, text.trim() === '', text.trim().trimEnd()];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = text.trim().startsWith('a')) {
  use(text.trim().startsWith('a'), text.trim().endsWith(search), text.trim().startsWith(' a'), text.trimStart().startsWith('a'), text.trim().split(/\s+/), text.trim().length, text.trim() === '', text.trim().trimEnd());
  return value;
}
</script>
<template>
  <p v-if="shown" :title="text.trim().startsWith('a')" @click="use(text.trim().endsWith(search))">{{ text.trim().startsWith(' a') }}</p>
  <p v-else :[`a${1}`]="text.trimStart().startsWith('a')" @click="() => { read(); use(text.trim().split(/\s+/)); }">{{ use(text.trim().length) }}</p>
  <p v-if="shown" :title="text.trim() === ''" @click="use(text.trim().trimEnd())">{{ text.trim().startsWith('a') }}</p>
  <p v-else :[`a${1}`]="text.trim().endsWith(search)" @click="() => { read(); use(text.trim().startsWith(' a')); }">{{ use(text.trimStart().startsWith('a')) }}</p>
  <p :title="text.trim().startsWith('a')">{{ text.trim().startsWith('a') }}</p>
  <p :title="text.trim().endsWith(search)">{{ text.trim().endsWith(search) }}</p>
  <p :title="text.trim().startsWith(' a')">{{ text.trim().startsWith(' a') }}</p>
  <p :title="text.trimStart().startsWith('a')">{{ text.trimStart().startsWith('a') }}</p>
  <p :title="text.trim().split(/\s+/)">{{ text.trim().split(/\s+/) }}</p>
  <p :title="text.trim().length">{{ text.trim().length }}</p>
  <p :title="text.trim() === ''">{{ text.trim() === '' }}</p>
  <p :title="text.trim().trimEnd()">{{ text.trim().trimEnd() }}</p>
  <p v-for="item in [text.trim().split(/\s+/)]" :key="String(item)" v-bind="{ a: text.trim().length }" :style="{ color: text.trim() === '' }"></p>
  <slot v-slot="{ a = text.trim().trimEnd() }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
