#!/usr/bin/env python3
"""Makes Tally/Food/foods.tsv, the packaged foods sold in Singapore and Malaysia that the app knows offline.

Source: Open Food Facts, https://huggingface.co/datasets/openfoodfacts/product-database (food.parquet, about 8 GB).
The data is under the Open Database License, so foods.tsv is too. Run: pip install duckdb; make-foods.py food.parquet
"""
import pathlib, sys
import duckdb

MACROS = ["proteins", "carbohydrates", "fat", "sugars"]


def clean(text):
    return " ".join((text or "").split())


def code13(code):
    """The same number however it was written: 8 digits, or 13 with zeros in front. None for codes that aren't shop barcodes."""
    digits = (code or "").lstrip("0")
    if not digits.isdigit() or not 6 <= len(digits) <= 13:
        return None
    return digits.zfill(8 if len(digits) <= 8 else 13)


def believable(kcal, grams):
    protein, carbs, fat, sugar = grams
    if not 0 <= kcal <= 902 or any(g is not None and not 0 <= g <= 100.5 for g in grams):
        return False
    if sum(g or 0 for g in (protein, carbs, fat)) > 105 or (None not in (sugar, carbs) and sugar > carbs + 1):
        return False
    if None in (protein, carbs, fat):
        return kcal > 0
    worked_out = 4 * protein + 4 * carbs + 9 * fat
    # Fibre and sweeteners make the label lower than this; alcohol makes it higher, but rarely by much per 100 ml.
    return worked_out * 0.6 - 25 <= kcal <= worked_out * 1.25 + 45


def main(source):
    rows = duckdb.sql(f"""
        select code, product_name, brands, try_cast(serving_quantity as double), nutriments from '{source}'
        where (list_contains(countries_tags, 'en:singapore') or list_contains(countries_tags, 'en:malaysia')
               or (code like '888%' and length(code) = 13)) and not coalesce(obsolete, false)
        order by coalesce(unique_scans_n, 0) desc, code""").fetchall()
    out, dropped = {}, 0
    for code, names, brands, serving, nutriments in rows:
        code = code13(code)
        names = {n["lang"]: clean(n["text"]) for n in names or []}
        name = names.get("en") or names.get("main") or next(iter(names.values()), "")
        values = {n["name"]: n["100g"] for n in nutriments or []}
        kcal = values.get("energy-kcal")
        if kcal is None and values.get("energy") is not None:
            kcal = values["energy"] / 4.184
        if not code or len(name) < 2 or kcal is None or code in out:
            continue
        grams = [values.get(m) for m in MACROS]
        if not believable(kcal, grams):
            dropped += 1
            continue
        number = lambda n: "" if n is None else f"{n:.1f}".rstrip("0").rstrip(".")
        serving = serving if serving and 1 <= serving <= 1000 else None
        out[code] = [code, name[:80], clean((brands or "").split(",")[0])[:40], number(kcal), number(serving), *map(number, grams)]
    path = pathlib.Path(__file__).parent.parent / "Tally/Food/foods.tsv"
    path.write_text("".join("\t".join(r) + "\n" for r in out.values()), encoding="utf-8")
    print(f"{len(rows)} products, {len(out)} written, {dropped} left out because their numbers don't add up")


main(sys.argv[1])
