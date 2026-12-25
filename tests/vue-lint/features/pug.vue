<template lang="pug">
//- a comment of pug
div.page(:class="{active: isActive}" title='Page')
  h1#main {{title}} and {{ more | upper }}
  ul: li(v-for="item in items") {{ item.name }}
  my-component.a(v-for="(item, index) of items", :key='item.id' :fooBar="item.id" @click="count++" #default="{ row, other }"): b {{ row }}
  p.
    Text of a block {{ count+1 }}
    and {{ missing }}
  p
    | piped {{ items.length }}
    |   more
  img(src="x.png" alt = "y")
  input(v-model.trim="value" disabled)
  a(v-bind:href="{
    a: 1,
      b: [2,3],
  }") #[em inner {{ title }}] after
  template(v-if="isActive && 'x'=='x'")
    span(v-text="title") text
</template>

<script setup lang="ts">
import MyComponent from './my-component.vue';
import Unused from './unused.vue';
const items = [{ id: 1, name: 'a' }], title = 'Title', isActive = true;
let count = 0, value = '';
let never = 1;
</script>
