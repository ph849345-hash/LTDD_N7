#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
SmartCook Food Image Downloader  v5
=====================================
Nguon anh THAT cua mon an:
  1. TheMealDB  — themealdb.com  (anh thuc te cua mon an, mien phi, khong can key)
  2. TheMealDB category browse  — lay anh bat ky trong cung the loai
  3. Picsum  — fallback cuoi cung neu mat mang hoan toan

Chay: python tools/download_food_images.py
"""

import json
import time
import random
import urllib.request
import urllib.parse
from pathlib import Path

PROJECT_ROOT = Path(__file__).parent.parent
ASSETS_DIR   = PROJECT_ROOT / "frontend" / "assets" / "images"
IMG_W, IMG_H = 800, 600
DELAY        = 0.4

HEADERS = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"}

# ─────────────────────────────────────────────────────────────────────────────
# MAPPING: filename → (MealDB search, MealDB category fallback, Picsum seed)
# ─────────────────────────────────────────────────────────────────────────────

RECIPE_IMAGES = {
    # filename                (MealDB search query,     MealDB category, picsum seed)
    "ca_hoi_sot_mat_ong":    ("salmon",                 "Seafood",       "food-salmon"),
    "bun_ga_tron":           ("chicken noodle",         "Chicken",       "food-chicken"),
    "canh_bi_nau_tom":       ("pumpkin soup",           "Seafood",       "food-soup"),
    "salad_bo_trung":        ("beef salad",             "Beef",          "food-salad"),
    "com_chien":             ("fried rice",             "Miscellaneous", "food-rice"),
    "pho_bo":                ("beef noodle soup",       "Beef",          "food-pho"),
    "bun_bo":                ("spicy beef noodle",      "Beef",          "food-noodle"),
    "ga_chien":              ("fried chicken",          "Chicken",       "food-fry"),
    "ca_kho":                ("fish stew",              "Seafood",       "food-fish"),
    "mi_y":                  ("spaghetti bolognese",    "Pasta",         "food-pasta"),
    "banh_mi":               ("vietnamese sandwich",    "Miscellaneous", "food-sandwich"),
    "hu_tieu":               ("noodle soup",            "Miscellaneous", "food-noodles"),
    "bun_rieu":              ("crab soup",              "Seafood",       "food-crab"),
    "canh_chua":             ("sweet sour soup",        "Seafood",       "food-soup2"),
    "thit_kho":              ("pork belly",             "Pork",          "food-pork"),
    "ga_hap_gung":           ("steamed chicken",        "Chicken",       "food-steam"),
    "dau_phu_sot_ca":        ("tofu",                   "Vegan",         "food-tofu"),
    "rau_muong_xao":         ("stir fry",               "Vegan",         "food-stirfry"),
    "trung_chien":           ("omelette",               "Breakfast",     "food-egg"),
    "chao_ga":               ("chicken porridge",       "Chicken",       "food-porridge"),
    "banh_xeo":              ("pancake",                "Miscellaneous", "food-pancake"),
    "goi_cuon":              ("spring rolls",           "Starter",       "food-springroll"),
    "bun_cha":               ("grilled pork",           "Pork",          "food-grillpork"),
    "che_ba_mau":            ("dessert",                "Dessert",       "food-dessert"),
    "banh_cuon":             ("rice rolls",             "Miscellaneous", "food-rollrice"),
    "com_ga_hoi_an":         ("chicken rice",           "Chicken",       "food-chickenrice"),
    "mi_quang":              ("turmeric noodle",        "Miscellaneous", "food-turmeric"),
    "bo_luc_lac":            ("beef steak",             "Beef",          "food-steak"),
    "suon_xao_chua_ngot":    ("sweet sour pork",        "Pork",          "food-sweetsour"),
    "ga_nuong_sa_te":        ("grilled chicken",        "Chicken",       "food-grillchicken"),
    "ca_tim_nuong":          ("baked eggplant",         "Vegan",         "food-eggplant"),
    "bap_xao_bo":            ("corn",                   "Side",          "food-corn"),
    "dau_hu_chien":          ("fried tofu",             "Vegan",         "food-friedtofu"),
    "banh_canh":             ("thick noodle",           "Miscellaneous", "food-thicknoodle"),
    "lau_thai":              ("thai soup",              "Miscellaneous", "food-thai"),
    "com_tam":               ("broken rice",            "Miscellaneous", "food-brokenrice"),
    "pho_ga":                ("chicken soup",           "Chicken",       "food-chickensoup"),
}

INGREDIENT_IMAGES = {
    # filename        (TheMealDB ingredient name,  MealDB category,  picsum seed)
    "ca_chua":   ("Tomatoes",       "Vegetarian", "ing-tomato"),
    "trung_ga":  ("Eggs",           "Breakfast",  "ing-egg"),
    "rau_cai":   ("Cabbage",        "Vegan",      "ing-veg"),
    "sua_tuoi":  ("Milk",           "Miscellaneous","ing-milk"),
    "thit_bo":   ("Beef",           "Beef",       "ing-beef"),
    "thit_heo":  ("Pork",           "Pork",       "ing-pork"),
    "thit_ga":   ("Chicken",        "Chicken",    "ing-chicken"),
    "ca_tuoi":   ("Salmon",         "Seafood",    "ing-fish"),
    "tom_tuoi":  ("Prawns",         "Seafood",    "ing-shrimp"),
    "ca_rot":    ("Carrots",        "Vegan",      "ing-carrot"),
    "khoai_tay": ("Potatoes",       "Side",       "ing-potato"),
    "hanh":      ("Onions",         "Vegan",      "ing-onion"),
    "toi":       ("Garlic",         "Vegan",      "ing-garlic"),
    "gung":      ("Ginger",         "Vegan",      "ing-ginger"),
    "nam":       ("Mushrooms",      "Vegan",      "ing-mushroom"),
    "bo_sap":    ("Avocado",        "Vegan",      "ing-avocado"),
    "bi_xanh":   ("Courgettes",     "Vegan",      "ing-zucchini"),
    "ot_do":     ("Red Chilli",     "Vegan",      "ing-chili"),
    "rau_muong": ("Spinach",        "Vegan",      "ing-spinach"),
    "dau_phu":   ("Tofu",           "Vegan",      "ing-tofu"),
    "chanh":     ("Lemon",          "Vegan",      "ing-lemon"),
    "dau_xanh":  ("Green Beans",    "Vegan",      "ing-beans"),
    "nuoc_mam":  ("Fish Sauce",     "Miscellaneous","ing-sauce"),
    "bun":       ("Rice Noodles",   "Miscellaneous","ing-noodle"),
    "com_trang": ("White Rice",     "Side",       "ing-rice"),
    "banh_pho":  ("Flat Noodles",   "Pasta",      "ing-pasta"),
    "tieu":      ("Black Pepper",   "Miscellaneous","ing-pepper"),
    "dau_an":    ("Vegetable Oil",  "Miscellaneous","ing-oil"),
    "bo_lat":    ("Butter",         "Miscellaneous","ing-butter"),
    "dua_leo":   ("Cucumber",       "Vegan",      "ing-cucumber"),
    "dau_phong": ("Peanut Butter",  "Starter",    "ing-peanut"),
    "rau_thom":  ("Coriander",      "Vegan",      "ing-coriander"),
    "mat_ong":   ("Honey",          "Dessert",    "ing-honey"),
}

COOKING_STEP_IMAGES = {
    "so_che":          ("vegetable washing", "Vegan",       "step-wash"),
    "uop_nguyen_lieu": ("marinated meat",    "Beef",        "step-marinate"),
    "cat_thai":        ("chopping",          "Miscellaneous","step-chop"),
    "xao":             ("stir fry wok",      "Miscellaneous","step-wok"),
    "chien":           ("frying",            "Miscellaneous","step-fry"),
    "nau":             ("cooking soup",      "Miscellaneous","step-boil"),
    "trinh_bay":       ("plating",           "Miscellaneous","step-plate"),
    "buoc_1":          ("cooking prep",      "Miscellaneous","step-1"),
    "buoc_2":          ("cooking",           "Miscellaneous","step-2"),
    "buoc_3":          ("mixing",            "Miscellaneous","step-3"),
    "buoc_4":          ("seasoning",         "Miscellaneous","step-4"),
    "buoc_5":          ("finishing",         "Miscellaneous","step-5"),
}

BANNER_IMAGES = {
    "home_hero":     ("vietnamese food",  "Miscellaneous", "banner-home"),
    "food_hero":     ("asian food",       "Miscellaneous", "banner-food"),
    "spring_banner": ("fresh salad",      "Vegan",         "banner-spring"),
    "summer_banner": ("cold food",        "Miscellaneous", "banner-summer"),
    "autumn_banner": ("warm soup",        "Miscellaneous", "banner-autumn"),
    "winter_banner": ("hot pot",          "Miscellaneous", "banner-winter"),
}

# ─────────────────────────────────────────────────────────────────────────────
# HELPERS
# ─────────────────────────────────────────────────────────────────────────────

def http_get_bytes(url: str, timeout: int = 15) -> bytes | None:
    try:
        req = urllib.request.Request(url, headers=HEADERS)
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = r.read()
            return data if len(data) > 10000 else None
    except Exception as e:
        print(f"      ! {type(e).__name__}: {e}")
        return None

def save_file(data: bytes, dest: Path):
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(data)

# ─────── TheMealDB ───────────────────────────────────────────────────────────

def mealdb_search(query: str) -> str | None:
    """Tim anh theo ten mon an. Tra ve URL anh hoac None."""
    url = f"https://www.themealdb.com/api/json/v1/1/search.php?s={urllib.parse.quote(query)}"
    try:
        req = urllib.request.Request(url, headers=HEADERS)
        with urllib.request.urlopen(req, timeout=12) as r:
            obj = json.loads(r.read())
        meals = obj.get("meals") or []
        if meals:
            return meals[0].get("strMealThumb")
    except Exception as e:
        print(f"      ! MealDB search: {e}")
    return None

def mealdb_category(category: str) -> str | None:
    """Lay anh bat ky trong cung the loai."""
    url = f"https://www.themealdb.com/api/json/v1/1/filter.php?c={urllib.parse.quote(category)}"
    try:
        req = urllib.request.Request(url, headers=HEADERS)
        with urllib.request.urlopen(req, timeout=12) as r:
            obj = json.loads(r.read())
        meals = obj.get("meals") or []
        if meals:
            meal = random.choice(meals[:10])  # random trong 10 mon dau
            return meal.get("strMealThumb")
    except Exception as e:
        print(f"      ! MealDB category: {e}")
    return None

def picsum_url(seed: str) -> str:
    return f"https://picsum.photos/seed/{seed}/{IMG_W}/{IMG_H}"

# ─────────────────────────────────────────────────────────────────────────────
# PROCESS
# ─────────────────────────────────────────────────────────────────────────────

def process(mapping: dict, subfolder: str) -> tuple[int, int]:
    folder = ASSETS_DIR / subfolder
    folder.mkdir(parents=True, exist_ok=True)
    ok = skip = 0

    for name, (search, category, picsum_seed) in mapping.items():
        dest = folder / f"{name}.jpg"

        if dest.exists() and dest.stat().st_size > 10000:
            print(f"  v [CO ROI]  {name}.jpg ({dest.stat().st_size//1024}KB)")
            skip += 1
            continue

        print(f"  ... {name}.jpg  [{search}]")

        # 1. TheMealDB search (anh thuc te cua mon an)
        thumb_url = mealdb_search(search)
        if thumb_url:
            data = http_get_bytes(thumb_url)
            if data:
                save_file(data, dest)
                print(f"    -> OK [TheMealDB - anh mon an that] {len(data)//1024}KB")
                ok += 1
                time.sleep(DELAY)
                continue

        # 2. TheMealDB category (van la anh mon an, khac ten)
        thumb_url = mealdb_category(category)
        if thumb_url:
            data = http_get_bytes(thumb_url)
            if data:
                save_file(data, dest)
                print(f"    -> OK [TheMealDB - anh cung the loai] {len(data)//1024}KB")
                ok += 1
                time.sleep(DELAY)
                continue

        # 3. Picsum fallback (khong phai anh mon an nhung dam bao co anh)
        data = http_get_bytes(picsum_url(picsum_seed))
        if data:
            save_file(data, dest)
            print(f"    -> OK [Picsum fallback] {len(data)//1024}KB")
            ok += 1
        else:
            print(f"    -> THAT BAI hoan toan")

        time.sleep(DELAY)

    return ok, skip

# ─────────────────────────────────────────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────────────────────────────────────────

def main():
    print()
    print("=" * 60)
    print("  SmartCook Image Downloader  v5")
    print("  Nguon: TheMealDB (anh mon an that) + Picsum fallback")
    print("  KHONG CAN API KEY")
    print("=" * 60)
    print(f"  Thu muc: {ASSETS_DIR}")
    print()

    batches = [
        (RECIPE_IMAGES,       "recipes",       "MON AN / CONG THUC"),
        (INGREDIENT_IMAGES,   "ingredients",   "NGUYEN LIEU"),
        (COOKING_STEP_IMAGES, "cooking_steps", "BUOC NAU AN"),
        (BANNER_IMAGES,       "banners",       "BANNER"),
    ]

    total_ok = total_skip = 0
    for mapping, folder, label in batches:
        print(f"\n--- {label} ({len(mapping)} anh) ---")
        s, sk = process(mapping, folder)
        total_ok += s
        total_skip += sk
        print(f"    Ket qua: {s} moi, {sk} da co\n")

    print("=" * 60)
    print(f"  HOAN THANH: {total_ok} anh moi | {total_skip} anh da co san")
    if total_ok > 0:
        print()
        print("  BUOC TIEP THEO:")
        print("  1. Dung app Flutter (nhan 'q' trong terminal)")
        print("  2. Chay lai: flutter run")
        print("  3. Anh mon an that se hien thi!")
    print("=" * 60)
    print()

if __name__ == "__main__":
    main()
