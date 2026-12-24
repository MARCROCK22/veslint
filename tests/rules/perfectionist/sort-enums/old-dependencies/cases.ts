enum Old {
  c = 1,
  b = c,
  d = Old.a,
  a = c | (Old['b'] ? 1 : Old.c),
}
enum Text {
  z = 'z',
  y = `${Text.z}`,
  x = Text.y,
}
