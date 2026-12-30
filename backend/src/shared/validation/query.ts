/** Query text that must be one of a few words; anything else is the default. */
export const oneOf = <T extends string>(v: string | undefined, all: readonly T[], def: T): T =>
  all.includes(v as T) ? (v as T) : def;

/** A whole number from the query, 0 to [max]; anything else is the default. */
export const count = (v: string | undefined, def: number, max: number): number => {
  const n = Number(v);
  return v !== undefined && v !== '' && Number.isInteger(n) && n >= 0 ? Math.min(n, max) : def;
};
