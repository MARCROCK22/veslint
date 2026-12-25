let i = 0;
declare let o: any;
// Reported.
i++;
--i;
o.a++;
o['a']--;
++(i);
(i)++;
o!.a++;
(o as any).b--;
(<any>o)++;
(i!)++;
o.a.b[i++] = i--;
for (let j = 0; j < 1; j++) {}
for (; i < 1; i++, o.a--) {}
class C {
  #count = i++;
  next = () => this.#count++;
}
// Not reported.
i += 1;
i -= 1;
+ +i;
- -i;
export { C };
