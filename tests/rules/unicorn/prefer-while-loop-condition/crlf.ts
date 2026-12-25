declare let x: number;
while (true) {
  if (x) break;
  x++;
}
do {
  if (!x) break;
  x++;
} while (true);
