/**
 * Numbered parameters for SQL assembled from optional filters: p(value) adds the value and
 * returns its placeholder ($1, $2, ...). Values are never written into the SQL text.
 */
export function parameters(): { values: unknown[]; p: (value: unknown) => string } {
  const values: unknown[] = [];
  return {
    values,
    p: (value: unknown) => {
      values.push(value);
      return `$${values.length}`;
    },
  };
}

/** Escapes LIKE wildcards in a search term, for "ilike '%' || $n || '%'" (escape '\'). */
export const likeTerm = (term: string) => term.replace(/[\\%_]/g, (match) => `\\${match}`);
