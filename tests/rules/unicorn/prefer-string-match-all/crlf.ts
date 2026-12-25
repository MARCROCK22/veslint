const text = 'ñ 😀';
const regexp = /a/g;
let match;
while (
  (match = regexp.exec(text)) !== null
) {
  console.log(match);
}
