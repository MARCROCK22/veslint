declare const condition: boolean;
const blob = new Blob();
const form = new FormData();
const one = new File([blob], 'a.txt');
URL.createObjectURL(one);
const two = new File([(blob)], `a.txt`);
form.append('a', two);
{
  const three = new File([blob], 'a.txt');
  form.set('a', three, 'b.txt');
  const four = new File([blob], 'a.txt');
  form.set('a', (four));
}
if (condition) {
  /* a */ const five = new File([blob], 'a.txt');
  form.append('a', five);
}
{
  // b
  const six = new File([blob], 'a.txt');
  form.append('a', six);
}
{
  // c

  const seven = new File([blob], 'a.txt'); /* d */ URL.createObjectURL(seven);
}
{
  // e

  const eight = new File([blob], 'a.txt');
  // f
  URL.createObjectURL(eight);
}
{
  const nine = new File([blob], 'a.txt' /* g */);
  URL.createObjectURL(nine);
  const ten = new File([blob], 'a.txt'), other = 1;
  URL.createObjectURL(ten);
}
{
  const file = new File([blob], 'a.txt'); const url = URL.createObjectURL(file);
}
{
  const file = new File([blob], 'a.txt')
  const url = () => URL.createObjectURL(file)
}
function f() {
  const file = new File([blob], 'a.txt');
  return URL.createObjectURL(file);
}
switch (1) {
  case 1:
    const file = new File([blob], 'a.txt');
    URL.createObjectURL(file);
}
{
  const inner = new File([blob], 'a.txt');
  const outer = new File([inner], 'b.txt');
  URL.createObjectURL(outer);
}
{
  const typed = new Blob([], { type: 'a' });
  const file = new File([typed], 'a.txt');
  URL.createObjectURL(file);
  const wrapped = new Blob() as Blob;
  const second = new File([wrapped], 'a.txt');
  URL.createObjectURL(second);
  const third = new File([blob] as any, 'a.txt');
  URL.createObjectURL(third);
  const fourth = new File([blob], 'a.txt') as File;
  URL.createObjectURL(fourth);
  const fifth = new File([blob], 'a.txt');
  URL.createObjectURL(fifth as any);
}
{
  const file = new File([blob], 'a.txt');
  {
    const blob = 1;
    URL.createObjectURL(file);
  }
}
{
  const file = new File([blob], 'a.txt');
  (new FormData()).append('a', file);
}
export const exported = new File([blob], 'a.txt');
URL.createObjectURL(exported);
