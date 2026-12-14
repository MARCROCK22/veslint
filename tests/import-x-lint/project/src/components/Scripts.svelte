<script module lang="ts">
  // The header of the script.
  import { start } from '../app';
  import fs from 'node:fs';
  // Right after the imports.
  let shared = 1;
  export { shared };
  export { shared as again };
  export { start, fs };
</script>

<script lang="ts">
  // Not a header: the tag is before it.
  import type { User } from '../types';
  import os from 'node:os';
  import { type Role } from '../types';
  // The comment of the last import.
  const path = require('node:path');
  const first = require('./Counter.vue');
  const zlib = require('node:zlib');

  // Not next to it.
  export let user: User;
  export let role: Role = first(path, os, zlib, user)
  // What ends the script.
</script>

<p>{user} {role}</p>
