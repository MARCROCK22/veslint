export function top() {}
if (top) {
  function inner() {}
  var v = 1;
  inner(v);
}
label: function labelled() {}
function body() {
  label: function labelled() {}
  outer: inner: function labelledTwice() {}
}
switch (top) {
  default:
    function inCase() {}
}
class Static {
  static {
    function inStatic() {}
    label: function labelled() {}
    if (top) {
      function deep() {}
    }
  }
}
