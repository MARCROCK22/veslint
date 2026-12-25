<script lang="ts">
import assign from 'object-assign';
import 'core-js/stable/array';
import 'core-js/full/array/from';
export default {};
declare function require(name: string): any;
const flat = require('array.prototype.flat');
</script>

<script setup lang="ts">
import promise from 'es6-promise';
import regexp from 'regexp.escape';
import './object-assign';
const load = () => import('p-finally');
const loaded = require(`setprototypeof`);
</script>

<template>
  <p :title="require('object-assign')" @click="() => import('object-assign')">{{ load() }} {{ assign(promise, regexp, loaded) }}</p>
</template>
