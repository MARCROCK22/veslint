<script module lang="ts">
  import { DatabaseSync } from 'node:sqlite';
  const database = new DatabaseSync('a');
  export const find = (id: string) => database.prepare(`SELECT ${id}`);
</script>

<script lang="ts">
  let { id }: { id: string } = $props();
  const query = `SELECT ${id}`;
  database.exec(query);
</script>

<button onclick={() => database.exec(`SELECT ${id}`)}>{database.prepare(query).all()}</button>
