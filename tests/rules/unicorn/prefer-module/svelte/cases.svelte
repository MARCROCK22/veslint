<script module lang="ts">
  const fs = require('fs');
  require('path');
  exports.a = fs;
</script>
<script lang="ts">
  const {join} = require('path');
  module.exports = join;
  module.exports.b = __dirname;
</script>
