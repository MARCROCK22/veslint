<template>
  <div>
    <b :a="$el" />
  </div>
</template>
<script setup lang="ts">
import { getCurrentInstance, defineComponent } from 'vue'
const vm = getCurrentInstance()!
vm.proxy!.$el
const { $el } = vm.proxy!
const $elValue = $el
const Inner = defineComponent({ mounted() { this.$el; const { $el } = this } })
</script>
