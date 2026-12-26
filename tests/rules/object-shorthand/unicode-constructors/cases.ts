// `ignoreConstructors` looks at the first character that is no _ or $: in upper case or without case.
export const a = {
  É: function () {},
  é: function () {},
  _É: function () {},
  $é: function () {},
  ǅ: function () {},
  漢: function () {},
  _: function () {},
  '\ud83d': function () {},
  ß: function () {},
};
