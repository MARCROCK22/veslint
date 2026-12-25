declare const element: HTMLElement;
declare const anything: any;
declare let value: any;

// suggested
element.innerHTML = '<b>ñ</b>';
element.innerHTML = (value, '<b></b>');
(value || element).innerHTML = '<b></b>';
(value as HTMLElement).innerHTML = value ? 'a' : 'b';
(/* kept */ element).innerHTML = (/* kept */ 'a');
value = 1
;(element).innerHTML = value;
void (element.innerHTML = 'a');
for (element.innerHTML = 'a'; ;) break;
if (value) element.innerHTML = 'a'
else element.innerHTML = 'b';

// reported alone
value = element.innerHTML = '<b></b>';
element.innerHTML += '<b></b>';
element.innerHTML ??= '<b></b>';
element.innerHTML /* comment */ = '<b></b>';
const arrow = () => element.innerHTML = 'a';

// not reported
element.innerHTML;
element['innerHTML'] = 'a';
[element.innerHTML] = ['a'];
element.innerHTML++;
value = element.innerHTML;
anything.innerHTML();
export { arrow };
