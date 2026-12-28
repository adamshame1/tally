import Foundation

/// Built-in foods, so common meals work offline.
///
/// `Macros` lists grams of protein, carbs, fat and sugar for the portion, in that order.
/// "published": protein, carbs and fat from KK Women's and Children's Hospital via healthxchange.sg.
/// "published, scaled": the same source, adjusted from its portion or closest version to the calories here.
/// Everything else, and sugar for every hawker dish and drink, is a rough estimate that fits the calories.
enum FoodTable {
    static let all = hawker + drinks + staples

    /// Health Promotion Board iDAT figures, as republished by danielfooddiary.com.
    /// One normal portion: a 23 cm plate or a 16.5 cm bowl.
    static let hawker: [FoodRef] = [
        FoodRef(name: "Murtabak (mutton)", kcal: 1102, portion: "1 portion", macros: Macros(44, 115, 50, 10)), // published, scaled
        FoodRef(name: "Fried ee mee with seafood", kcal: 1010, portion: "1 portion", macros: Macros(32, 108, 50, 6)),
        FoodRef(name: "Nasi goreng sayur", kcal: 920, portion: "1 portion", macros: Macros(26, 128, 33, 8)),
        FoodRef(name: "Claypot rice", kcal: 896, portion: "1 portion", macros: Macros(36, 116, 32, 6)),
        FoodRef(name: "Ban mian, fish head soup", kcal: 833, portion: "1 portion", macros: Macros(42, 86, 36, 6)),
        FoodRef(name: "Nasi briyani chicken", kcal: 877, portion: "1 portion", macros: Macros(39, 102, 35, 7), aliases: ["chicken briyani", "chicken biryani"]), // published
        FoodRef(name: "Pad thai", kcal: 840, portion: "1 portion", macros: Macros(30, 104, 34, 18)),
        FoodRef(name: "Ngoh hiang mixed items", kcal: 805, portion: "1 portion", macros: Macros(28, 72, 45, 8), aliases: ["ngoh hiang"]),
        FoodRef(name: "Lontong with sayur lodeh", kcal: 798, portion: "1 portion", macros: Macros(46, 64, 40, 9), aliases: ["lontong"]), // published
        FoodRef(name: "Char kway teow", kcal: 745, portion: "1 portion", macros: Macros(23, 76, 38, 10), aliases: ["ckt"]), // published
        FoodRef(name: "Fried fish beehoon soup with milk", kcal: 730, portion: "1 portion", macros: Macros(34, 78, 31, 7)),
        FoodRef(name: "Mui fan", kcal: 719, portion: "1 portion", macros: Macros(32, 90, 25, 5)),
        FoodRef(name: "Laksa", kcal: 700, portion: "1 portion", macros: Macros(20, 69, 38, 8)), // published, scaled
        FoodRef(name: "Beef hor fun", kcal: 697, portion: "1 portion", macros: Macros(28, 82, 28, 5)),
        FoodRef(name: "Curry noodles", kcal: 695, portion: "1 portion", macros: Macros(24, 66, 37, 8), aliases: ["curry mee"]),
        FoodRef(name: "Mee siam", kcal: 694, portion: "1 portion", macros: Macros(28, 92, 24, 18)), // published
        FoodRef(name: "Fried Hong Kong noodles", kcal: 693, portion: "1 portion", macros: Macros(26, 82, 29, 6)),
        FoodRef(name: "Mee goreng", kcal: 692, portion: "1 portion", macros: Macros(25, 84, 28, 12)), // published, scaled
        FoodRef(name: "Seafood claypot noodles", kcal: 677, portion: "1 portion", macros: Macros(34, 82, 23, 5)),
        FoodRef(name: "Beef ball kway teow soup", kcal: 656, portion: "1 portion", macros: Macros(32, 84, 21, 4)),
        FoodRef(name: "Kway chap", kcal: 650, portion: "1 portion", macros: Macros(33, 70, 26, 5)), // published
        FoodRef(name: "Oyster omelette", kcal: 645, portion: "1 portion", macros: Macros(22, 44, 42, 3), aliases: ["orh luak"]),
        FoodRef(name: "Chicken teriyaki don", kcal: 641, portion: "1 portion", macros: Macros(32, 92, 16, 14)),
        FoodRef(name: "Chicken rice", kcal: 617, portion: "1 portion", macros: Macros(25, 76, 23, 3)), // published, scaled
        FoodRef(name: "Char siew rice", kcal: 605, portion: "1 portion", macros: Macros(24, 91, 16, 14)), // published
        FoodRef(name: "Braised duck rice", kcal: 604, portion: "1 portion", macros: Macros(22, 89, 18, 6), aliases: ["duck rice"]), // published, scaled
        FoodRef(name: "Lor mee", kcal: 595, portion: "1 portion", macros: Macros(23, 85, 17, 8)), // published, scaled
        FoodRef(name: "Chendol", kcal: 593, portion: "1 portion", macros: Macros(6, 92, 22, 50)),
        FoodRef(name: "Fried carrot cake, black", kcal: 585, portion: "1 portion", macros: Macros(12, 62, 32, 14), aliases: ["chai tow kway", "carrot cake black"]),
        FoodRef(name: "Cai fan, 1 meat 2 veg", kcal: 580, portion: "1 portion", macros: Macros(24, 74, 21, 6), aliases: ["cai fan", "chye peng", "cai png", "economy rice", "mixed rice"]),
        FoodRef(name: "Roti prata with egg, 2 pieces", kcal: 576, portion: "1 portion", macros: Macros(16, 68, 26, 6), aliases: ["egg prata"]),
        FoodRef(name: "Fried rice", kcal: 576, portion: "1 portion", macros: Macros(18, 79, 21, 2)), // published, scaled
        FoodRef(name: "Mee rebus", kcal: 571, portion: "1 portion", macros: Macros(23, 82, 17, 12)), // published
        FoodRef(name: "Rojak, Chinese style", kcal: 559, portion: "1 portion", macros: Macros(14, 74, 23, 34), aliases: ["rojak"]),
        FoodRef(name: "Soya sauce chicken rice", kcal: 551, portion: "1 portion", macros: Macros(27, 74, 16, 5)),
        FoodRef(name: "Hokkien mee", kcal: 522, portion: "1 portion", macros: Macros(18, 69, 19, 3)), // published
        FoodRef(name: "Bak chor mee", kcal: 511, portion: "1 portion", macros: Macros(20, 57, 23, 5), aliases: ["bcm", "minced meat noodles"]), // published
        FoodRef(name: "Nasi lemak with egg and ikan bilis", kcal: 494, portion: "1 portion", macros: Macros(13, 80, 14, 5), aliases: ["nasi lemak"]), // published
        FoodRef(name: "Fishball noodles, dry", kcal: 482, portion: "1 portion", macros: Macros(25, 72, 10, 5), aliases: ["fishball noodles", "dry fishball noodles"]), // published, scaled
        FoodRef(name: "Ban mian", kcal: 475, portion: "1 portion", macros: Macros(22, 48, 22, 3)), // published
        FoodRef(name: "Satay bee hoon", kcal: 462, portion: "1 portion", macros: Macros(22, 52, 18, 10)),
        FoodRef(name: "Prawn noodles, dry", kcal: 461, portion: "1 portion", macros: Macros(21, 60, 15, 5), aliases: ["prawn noodles", "prawn mee"]),
        FoodRef(name: "Ipoh hor fun", kcal: 452, portion: "1 portion", macros: Macros(22, 58, 14, 4)),
        FoodRef(name: "Curry chicken", kcal: 450, portion: "1 portion", macros: Macros(32, 14, 30, 4), aliases: ["chicken curry"]),
        FoodRef(name: "Mee soto", kcal: 433, portion: "1 portion", macros: Macros(19, 60, 13, 4)), // published
        FoodRef(name: "Pork satay with sauce", kcal: 427, portion: "1 portion", macros: Macros(28, 24, 24, 14)),
        FoodRef(name: "Wanton noodles, dry", kcal: 411, portion: "1 portion", macros: Macros(19, 55, 12, 5), aliases: ["wanton mee", "wonton noodles", "wanton noodles"]), // published
        FoodRef(name: "Waffle with kaya", kcal: 400, portion: "1 portion", macros: Macros(7, 58, 16, 24)),
        FoodRef(name: "Bubur cha cha", kcal: 390, portion: "1 portion", macros: Macros(4, 58, 16, 28)),
        FoodRef(name: "Fishball noodle soup", kcal: 372, portion: "1 portion", macros: Macros(20, 59, 7, 3)), // published, scaled
        FoodRef(name: "Fried bee hoon", kcal: 369, portion: "1 portion", macros: Macros(8, 54, 13, 2)),
        FoodRef(name: "Masala thosai", kcal: 362, portion: "1 portion", macros: Macros(8, 54, 13, 4), aliases: ["masala dosa"]),
        FoodRef(name: "Nonya rice dumpling", kcal: 352, portion: "1 portion", macros: Macros(11, 54, 10, 9), aliases: ["bak chang"]),
        FoodRef(name: "Sliced fish bee hoon soup", kcal: 349, portion: "1 portion", macros: Macros(22, 48, 8, 2), aliases: ["fish bee hoon", "fish soup bee hoon"]), // published
        FoodRef(name: "Chwee kueh, 6 pieces", kcal: 342, portion: "1 portion", macros: Macros(5, 46, 15, 4), aliases: ["chwee kueh", "chwee kway"]),
        FoodRef(name: "Beancurd with syrup", kcal: 342, portion: "1 portion", macros: Macros(13, 52, 9, 38), aliases: ["tau huay"]),
        FoodRef(name: "Chicken curry puff", kcal: 339, portion: "1 portion", macros: Macros(10, 28, 21, 3), aliases: ["curry puff"]), // published, scaled
        FoodRef(name: "Bak kut teh", kcal: 324, portion: "1 portion", macros: Macros(28, 8, 20, 2), aliases: ["bkt"]),
        FoodRef(name: "Lor mai kai", kcal: 324, portion: "1 portion", macros: Macros(10, 48, 10, 3)),
        FoodRef(name: "Siew mai, 3 pieces", kcal: 315, portion: "1 portion", macros: Macros(15, 24, 18, 3)),
        FoodRef(name: "Yong tau foo, no noodles", kcal: 297, portion: "1 portion", macros: Macros(22, 22, 13, 4), aliases: ["yong tau foo", "ytf"]),
        FoodRef(name: "Pork porridge", kcal: 293, portion: "1 portion", macros: Macros(14, 44, 7, 1)), // published, scaled
        FoodRef(name: "Tau suan with you tiao", kcal: 293, portion: "1 portion", macros: Macros(7, 52, 6, 26), aliases: ["tau suan"]),
        FoodRef(name: "Pulut hitam", kcal: 290, portion: "1 portion", macros: Macros(5, 50, 8, 24)),
        FoodRef(name: "Macaroni chicken soup", kcal: 277, portion: "1 portion", macros: Macros(17, 36, 7, 3)),
        FoodRef(name: "Tom yam soup", kcal: 271, portion: "1 portion", macros: Macros(22, 18, 12, 7), aliases: ["tom yum soup"]),
        FoodRef(name: "Chee cheong fun, 2 rolls", kcal: 258, portion: "1 portion", macros: Macros(7, 42, 7, 5), aliases: ["chee cheong fun"]),
        FoodRef(name: "Ice kachang", kcal: 257, portion: "1 portion", macros: Macros(4, 56, 2, 44)),
        FoodRef(name: "Peanut soup", kcal: 255, portion: "1 portion", macros: Macros(8, 29, 12, 18)),
        FoodRef(name: "Goreng pisang, 1 piece", kcal: 197, portion: "1 portion", macros: Macros(1, 36, 5, 15), aliases: ["goreng pisang"]), // published
        FoodRef(name: "Barbecued chicken wings, 2 pieces", kcal: 196, portion: "1 portion", macros: Macros(18, 3, 12, 2), aliases: ["bbq chicken wings"]),
        FoodRef(name: "You tiao, 1 pair", kcal: 192, portion: "1 portion", macros: Macros(4, 22, 10, 1), aliases: ["you tiao"]),
        FoodRef(name: "Popiah", kcal: 188, portion: "1 portion", macros: Macros(7, 25, 7, 6)),
        FoodRef(name: "Cheng tng", kcal: 188, portion: "1 portion", macros: Macros(3, 43, 1, 34)),
        FoodRef(name: "Soon kueh", kcal: 89, portion: "1 portion", macros: Macros(2, 15, 2, 1), aliases: ["soon kway"]),
    ]

    /// Kopi and teh: HPB iDAT figures via Mothership and ladyironchef.
    /// Milo and siew dai: NUS canteen nutrition sheet.
    static let drinks: [FoodRef] = [
        FoodRef(name: "Kopi", kcal: 113, portion: "1 cup", macros: Macros(2, 19, 3, 18)),
        FoodRef(name: "Kopi O", kcal: 66, portion: "1 cup", macros: Macros(0, 16, 0, 16)),
        FoodRef(name: "Kopi O kosong", kcal: 5, portion: "1 cup", macros: Macros(0, 1, 0, 0), aliases: ["black coffee"]),
        FoodRef(name: "Kopi C", kcal: 87, portion: "1 cup", macros: Macros(2, 16, 2, 15)),
        FoodRef(name: "Teh", kcal: 153, portion: "1 cup", macros: Macros(3, 24, 5, 23)),
        FoodRef(name: "Teh O", kcal: 64, portion: "1 cup", macros: Macros(0, 16, 0, 16)),
        FoodRef(name: "Teh O kosong", kcal: 17, portion: "1 cup", macros: Macros(0, 4, 0, 0), aliases: ["plain tea"]),
        FoodRef(name: "Teh C", kcal: 129, portion: "1 cup", macros: Macros(4, 21, 3, 20)),
        FoodRef(name: "Teh C kosong", kcal: 26, portion: "1 cup", macros: Macros(2, 2, 1, 2)),
        FoodRef(name: "Teh tarik", kcal: 229, portion: "1 cup", macros: Macros(5, 36, 7, 34)),
        FoodRef(name: "Milo", kcal: 145, portion: "1 cup", macros: Macros(4, 23, 4, 17)),
        FoodRef(name: "Teh siew dai", kcal: 54, portion: "1 cup", macros: Macros(1, 8, 2, 8), aliases: ["teh siu dai"]),
        FoodRef(name: "Teh C siew dai", kcal: 56, portion: "1 cup", macros: Macros(2, 10, 1, 9), aliases: ["teh c siu dai"]),
        FoodRef(name: "Kopi O siew dai", kcal: 59, portion: "1 cup", macros: Macros(0, 15, 0, 15), aliases: ["kopi o siu dai"]),
        FoodRef(name: "Teh O siew dai", kcal: 25, portion: "1 cup", macros: Macros(0, 6, 0, 6), aliases: ["teh o siu dai"]),
    ]

    /// Typical published values for plain foods. Not checked against a source; edit freely.
    static let staples: [FoodRef] = [
        FoodRef(name: "White rice, cooked", kcal: 130, portion: "100 g", macros: Macros(2.7, 28.2, 0.3, 0.1), grams: 100, aliases: ["rice", "white rice"]),
        FoodRef(name: "Brown rice, cooked", kcal: 123, portion: "100 g", macros: Macros(2.7, 25.6, 1, 0.2), grams: 100, aliases: ["brown rice"]),
        FoodRef(name: "Egg", kcal: 72, portion: "1 large", macros: Macros(6.3, 0.4, 4.8, 0.2), grams: 50, aliases: ["boiled egg", "eggs"]),
        FoodRef(name: "Chicken breast, cooked", kcal: 165, portion: "100 g", macros: Macros(31, 0, 3.6, 0), grams: 100, aliases: ["chicken breast"]),
        FoodRef(name: "Salmon, cooked", kcal: 206, portion: "100 g", macros: Macros(22.1, 0, 12.4, 0), grams: 100, aliases: ["salmon"]),
        FoodRef(name: "Firm tofu", kcal: 144, portion: "100 g", macros: Macros(17.3, 2.8, 8.7, 0.6), grams: 100, aliases: ["tofu"]),
        FoodRef(name: "Pasta, cooked", kcal: 158, portion: "100 g", macros: Macros(5.8, 30.9, 0.9, 0.6), grams: 100, aliases: ["pasta"]),
        FoodRef(name: "Oats, dry", kcal: 152, portion: "40 g", macros: Macros(5.3, 27.1, 2.6, 0.4), grams: 40, aliases: ["oats", "oatmeal"]),
        FoodRef(name: "Sweet potato, baked", kcal: 90, portion: "100 g", macros: Macros(2, 20.7, 0.2, 6.5), grams: 100, aliases: ["sweet potato"]),
        FoodRef(name: "Broccoli, cooked", kcal: 35, portion: "100 g", macros: Macros(2.4, 7.2, 0.4, 1.4), grams: 100, aliases: ["broccoli"]),
        FoodRef(name: "Whole milk", kcal: 152, portion: "1 cup", macros: Macros(8.1, 12, 8, 12), grams: 249, aliases: ["milk"]),
        FoodRef(name: "Plain nonfat Greek yogurt", kcal: 100, portion: "170 g", macros: Macros(17.3, 6.1, 0.7, 5.5), grams: 170, aliases: ["greek yogurt", "yogurt", "yoghurt"]),
        FoodRef(name: "Banana", kcal: 105, portion: "1 medium", macros: Macros(1.3, 27, 0.4, 14.4), grams: 118, aliases: ["bananas"]),
        FoodRef(name: "Apple", kcal: 95, portion: "1 medium", macros: Macros(0.5, 25.1, 0.3, 18.9), grams: 182, aliases: ["apples"]),
        FoodRef(name: "Orange", kcal: 62, portion: "1 medium", macros: Macros(1.2, 15.4, 0.2, 12.2), grams: 131, aliases: ["oranges"]),
        FoodRef(name: "Avocado", kcal: 160, portion: "100 g", macros: Macros(2, 8.5, 14.7, 0.7), grams: 100, aliases: ["avocado"]),
        FoodRef(name: "Almonds", kcal: 164, portion: "28 g, a small handful", macros: Macros(6, 6.1, 14, 1.2), grams: 28, aliases: ["almond"]),
        FoodRef(name: "Peanut butter", kcal: 94, portion: "1 tablespoon", macros: Macros(3.6, 3.6, 8.2, 1.7), grams: 16),
        FoodRef(name: "Olive oil", kcal: 119, portion: "1 tablespoon", macros: Macros(0, 0, 13.5, 0), grams: 13.5),
    ]
}
