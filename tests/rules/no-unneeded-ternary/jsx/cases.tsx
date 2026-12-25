declare const a: any;
const one = <div title={a ? true : false}>{a ? false : true}</div>;
const two = <div title={a?true:true}>text{a?false:false}</div>;
const three = <div /> ? true : false;
export { one, two, three };
