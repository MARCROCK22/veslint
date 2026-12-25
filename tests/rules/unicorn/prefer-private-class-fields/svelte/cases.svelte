<script module lang="ts">
  class FieldsA {
    _a = 1;
    _b() { return this._a; }
    c() { return this._b(); }
  }
</script>
<script lang="ts">
  class FieldsB {
    _a = 1;
    _b() { return this._a; }
    c() { return this._b(); }
  }
</script>
<button onclick={() => { class Inner { _a = 1; b() { return this._a; } } }}>a</button>
