// Units for stock + recipes. Keep in sync with supabase/04_units.sql (unit_factor / unit_family).
// Stock is bought in a big unit (kg, l, dozen, tray…); recipes may use a lower unit (g, ml, pcs).

export type UnitId = "kg" | "g" | "l" | "ml" | "dozen" | "tray" | "packet" | "pcs";
type Family = "weight" | "volume" | "count";

export const UNITS: { id: UnitId; label: string; family: Family; perBase: number | "pack" }[] = [
  { id: "kg", label: "kg", family: "weight", perBase: 1000 }, // base = g
  { id: "g", label: "g", family: "weight", perBase: 1 },
  { id: "l", label: "litre (l)", family: "volume", perBase: 1000 }, // base = ml
  { id: "ml", label: "ml", family: "volume", perBase: 1 },
  { id: "dozen", label: "dozen (12 pcs)", family: "count", perBase: 12 }, // base = pcs
  { id: "tray", label: "tray (set pcs)", family: "count", perBase: "pack" },
  { id: "packet", label: "packet / box (set pcs)", family: "count", perBase: "pack" },
  { id: "pcs", label: "pcs", family: "count", perBase: 1 },
];

export const PACK_UNITS: string[] = ["tray", "packet"];

const find = (u?: string | null) => UNITS.find((x) => x.id === (u ?? "").trim().toLowerCase());

/** How many base units (g / ml / pcs) one `u` holds. null = unknown unit. */
export function unitFactor(u: string | null | undefined, pack = 1): number | null {
  const d = find(u);
  if (!d) return null;
  return d.perBase === "pack" ? Math.max(Number(pack) || 1, 1) : d.perBase;
}

/** Multiply a qty in `from` by this to get the qty in `to` (stock unit). 1 when not convertible. */
export function unitRatio(from: string | null | undefined, to: string | null | undefined, pack = 1): number {
  const a = find(from);
  const b = find(to);
  if (!a || !b || a.id === b.id || a.family !== b.family) return 1;
  return (unitFactor(a.id, pack) as number) / (unitFactor(b.id, pack) as number);
}

/** Units a recipe may use for a stock item kept in `stockUnit`: same family, no tray/packet unless it is the stock unit. */
export function recipeUnitsFor(stockUnit: string): string[] {
  const s = find(stockUnit);
  if (!s) return [stockUnit];
  return UNITS.filter((u) => u.family === s.family && (!PACK_UNITS.includes(u.id) || u.id === s.id)).map((u) => u.id);
}
