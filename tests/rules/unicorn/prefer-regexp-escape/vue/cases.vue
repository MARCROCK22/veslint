<script lang="ts">
import escapeStringRegexp from 'escape-string-regexp';
import { escapeRegExp } from 'lodash';
declare const text: string;
export const inModule = [escapeStringRegexp(text), escapeRegExp(text), text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), escapeStringRegexp(), text.replace(/[.*+?^$]/g, '\\$&')];
export default { name: 'cases' };
</script>
<script setup lang="ts">
import * as lodash from 'lodash-es';
const other_: string = 'x';
defineProps<{ shown: boolean }>();
const all = [escapeStringRegexp(text), escapeRegExp(text), lodash.escapeRegExp(text), text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), escapeStringRegexp(), text.replace(/[.*+?^$]/g, '\\$&')];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = escapeStringRegexp(text)) {
  use(escapeStringRegexp(text), escapeRegExp(text), lodash.escapeRegExp(text), text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), escapeStringRegexp(), text.replace(/[.*+?^$]/g, '\\$&'));
  return value;
}
</script>
<template>
  <p v-if="shown" :title="escapeStringRegexp(text)" @click="use(escapeRegExp(text))">{{ lodash.escapeRegExp(text) }}</p>
  <p v-else :[`a${1}`]="text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')" @click="() => { read(); use(escapeStringRegexp()); }">{{ use(text.replace(/[.*+?^$]/g, '\\$&')) }}</p>
  <p :title="escapeStringRegexp(text)">{{ escapeStringRegexp(text) }}</p>
  <p :title="escapeRegExp(text)">{{ escapeRegExp(text) }}</p>
  <p :title="lodash.escapeRegExp(text)">{{ lodash.escapeRegExp(text) }}</p>
  <p :title="text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')">{{ text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') }}</p>
  <p :title="escapeStringRegexp()">{{ escapeStringRegexp() }}</p>
  <p :title="text.replace(/[.*+?^$]/g, '\\$&')">{{ text.replace(/[.*+?^$]/g, '\\$&') }}</p>
  <p v-for="item in [escapeStringRegexp(text)]" :key="String(item)" v-bind="{ a: escapeRegExp(text) }" :style="{ color: lodash.escapeRegExp(text) }"></p>
  <slot v-slot="{ a = text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
