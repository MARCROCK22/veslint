<script setup lang="ts">
import type Typed from "./types.vue";

import inComponent from "./bom.vue";
import ByIs from "./both-scripts.vue";
import Font from "./crlf.vue";
import MyPanel from "./single-script.vue";
import {myPanel} from "./util";

const typed = 1;
</script>

<template>
  <MyPanel />

  <tr is="vue:by-is" />

  <component is="vue:in-component" />

  <div is="font" />

  <typed />
</template>
