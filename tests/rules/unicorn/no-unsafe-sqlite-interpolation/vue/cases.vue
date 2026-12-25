<script lang="ts">
import { DatabaseSync } from 'node:sqlite';
const database = new DatabaseSync('a');
export const find = (id: string) => database.prepare(`SELECT ${id}`);
</script>

<script setup lang="ts">
const id = 'a';
const query = `SELECT ${id}`;
database.exec(query);
</script>

<template>
  <button @click="database.exec(`SELECT ${id}`)">{{ database.prepare(query).all() }}</button>
</template>
