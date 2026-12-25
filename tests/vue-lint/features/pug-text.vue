<template lang="pug">
//- vue/html-indent of ESLint crashes on the text blocks of pug. Each one is the last of its
//- parent: the tokenizer closes the parent of one that another tag follows.
div
  p one
  p.
    Text of a block {{ count+1 }}
    and {{ missing }}, {{ title}}
div
  p(v-text='title').
    one line
div
  pre.
      kept   {{ more | upper }}
        as it is
div
  .note.
    a class #[b {{ count }}] and #[em(:title='title') more]
div
  style(v-if="title && 'a'=='b'").
    a { color: red }
div
  section
    p.
      a block that ends three {{ title }}
p: b {{ count }}
footer
  p.
    the last block {{ title }}
</template>

<script setup lang="ts">
const title = 'Title';
let count = 0;
</script>
