<template>
  <div>
    <p v-text="`bare`" />
    <p v-text="'bare'" />
    <p v-text="``" />
    <p v-text="`a${b}`" />
    <p v-text="1" />
    <p v-text="null" />
    <p v-text="`(`" />
  </div>
</template>
