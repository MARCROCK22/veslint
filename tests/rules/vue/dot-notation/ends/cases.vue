<script setup lang="ts">
declare const foo: any;
</script>

<!-- What follows the bracket: the end of a mustache and of a tag are no punctuators of JavaScript. -->
<template>
  <p>{{foo['bar']}}</p>
  <p>{{ foo['bar']}}</p>
  <p>{{foo['bar'] }}</p>
  <p>{{foo['bar']/* comment */}}</p>
  <p>{{(foo['bar'])}}</p>
  <p>{{foo['a']['b']}}</p>
  <p>{{foo['bar']|up}}</p>
  <p>{{foo['a'] + foo['b']}}</p>
  <p>{{foo&#91;'bar'&#93;}}</p>
  <p>{{typeof foo['bar']}}</p>
  <div :a=foo['bar']></div>
  <div :a=foo['bar'] :b="foo['bar']" :c='foo["bar"]' @click=foo['run']()></div>
  <div :[foo['key']]=foo['x']></div>
  <li v-for="x in foo['list']">{{x['y']}}</li>
  <my-list v-slot="{ a = foo['b']}">{{a}}</my-list>
</template>
