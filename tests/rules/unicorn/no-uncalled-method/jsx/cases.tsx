const list = [1, 2];
const text = 'ñ';
declare const Box: any;
export const a = <Box map={list.map} trim={text.trim} {...list.at}>{list.map}{text.trim()}</Box>;
export const b = <list.map />;
