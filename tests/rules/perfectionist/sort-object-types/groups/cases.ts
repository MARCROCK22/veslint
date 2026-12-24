type Groups = {
  optional?: string;
  required: string;
  method(): void;
  multiline: {
    b: 1;
    a: 1;
  };

  optionalMethod?(): void;
  [key: string]: unknown;
};
