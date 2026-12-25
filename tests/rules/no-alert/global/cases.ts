declare global {
  var alert: any;
  interface Window { a: 1 }
}
alert('x');
window.alert('x');
namespace NodeJS { export const confirm: any = 1; confirm('x'); }
interface confirm {}
type prompt = string;
confirm('x');
prompt('x');
export {};
