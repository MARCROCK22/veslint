<template>
  <div>
    <font>x</font>
    <center />
    <CENTER>x</CENTER>
    <Center>x</Center>
    <marquee is="vue:foo" />
    <marquee is />
    <blink :is="foo" />
    <blink v-bind:is="foo" />
    <blink :[is]="foo" />
    <tt v-is="'foo'" />
    <svg><font>x</font><foreignObject><font>y</font></foreignObject></svg>
    <math><big>x</big></math>
    <p>
      <strike><big>nested</big></strike>
    </p>
    <param name="a">
    <big-comp />
    <b />
  </div>
</template>
