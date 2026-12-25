<template>
  <div>
    <b @click="$emit('CLICK')" />
    <b @click="$emit('Click')" />
    <b @click="$emit('key-down')" />
    <b @click="$emit('keydown')" />
    <b @click="$emit('mouse_enter')" />
    <b @click="$emit('dblClick')" />
    <b @click="$emit('dblclick')" />
    <b @click="$emit('update:click')" />
  </div>
</template>
<script setup lang="ts">
const emit = defineEmits(['Click', 'click', 'KEYDOWN', 'key-up', 'keyup', 'focusIn'])
emit('Submit')
emit('submit')
</script>
