import Foundation

enum WordBank {
    static func generateWords(for language: TypingLanguage, count: Int) -> [String] {
        let pool = pools[language] ?? english
        guard !pool.isEmpty, count > 0 else { return [] }
        var result: [String] = []
        result.reserveCapacity(count)
        var last = ""
        for _ in 0..<count {
            var next = pool.randomElement() ?? "type"
            var attempts = 0
            while next == last && attempts < 6 {
                next = pool.randomElement() ?? next
                attempts += 1
            }
            result.append(next)
            last = next
        }
        return result
    }

    static func generateTrainingWords(
        for language: TypingLanguage,
        count: Int,
        state: LanguageTrainingState
    ) -> [String] {
        let pool = pools[language] ?? english
        guard !pool.isEmpty, count > 0 else { return [] }

        let focus = state.focusKeys
        let focusSet = Set(focus)

        var prefixSums: [Double] = []
        prefixSums.reserveCapacity(pool.count)
        var runningSum: Double = 0

        for word in pool {
            var score = 0.14
            var matchedFocus: Set<String> = []
            var unmasteredHitsBonus: Double = 0

            for ch in word {
                let key = String(ch)
                let stat = state.keyStats[key]
                let w = stat?.weight ?? 0
                let hits = stat?.hits ?? 0
                if focusSet.contains(key) {
                    matchedFocus.insert(key)
                    score += 2.5 + w * 0.65
                } else if w > 0.2 {
                    score += w * 0.35
                }
                if hits < LanguageTrainingState.targetHitsPerLetter {
                    let deficit = 1.0 - (Double(hits) / Double(LanguageTrainingState.targetHitsPerLetter))
                    unmasteredHitsBonus += deficit * (focusSet.isEmpty ? 1.4 : 0.95)
                }
            }

            if focusSet.isEmpty {
                score += Double(min(6, Set(word).count)) * 0.45
            } else {
                if matchedFocus.count >= 2 {
                    score += Double(matchedFocus.count - 1) * 1.8
                }
                let len = word.count
                if state.level <= 2 && (3...5).contains(len) {
                    score *= 1.25
                } else if (3...5).contains(state.level) && (5...7).contains(len) {
                    score *= 1.25
                } else if state.level >= 6 && (len >= 6 || matchedFocus.count >= 2) {
                    score *= 1.35
                }
            }

            score += min(4.5, unmasteredHitsBonus)
            runningSum += max(0.05, score)
            prefixSums.append(runningSum)
        }

        let totalWeight = runningSum
        guard totalWeight > 0 else {
            return generateWords(for: language, count: count)
        }

        var result: [String] = []
        result.reserveCapacity(count)
        var recent: [String] = []

        for _ in 0..<count {
            var picked = pool[0]
            for _ in 0..<8 {
                let target = Double.random(in: 0..<totalWeight)
                let idx = lowerBound(in: prefixSums, target: target)
                let candidate = pool[min(pool.count - 1, idx)]
                picked = candidate
                if !recent.contains(candidate) {
                    break
                }
            }
            result.append(picked)
            recent.append(picked)
            if recent.count > 3 {
                recent.removeFirst()
            }
        }
        return result
    }

    private static func lowerBound(in prefixSums: [Double], target: Double) -> Int {
        var low = 0
        var high = prefixSums.count - 1
        while low < high {
            let mid = (low + high) >> 1
            if prefixSums[mid] < target {
                low = mid + 1
            } else {
                high = mid
            }
        }
        return low
    }

    private static let pools: [TypingLanguage: [String]] = [
        .english: english,
        .russian: russian,
        .german: german,
        .french: french,
        .spanish: spanish,
        .italian: italian,
        .portuguese: portuguese,
        .polish: polish,
        .ukrainian: ukrainian,
        .turkish: turkish
    ]

    private static let english: [String] = [
        "the", "be", "of", "and", "to", "in", "it", "you", "that", "have",
        "was", "for", "on", "are", "with", "as", "they", "at", "one", "all",
        "would", "there", "their", "what", "out", "about", "who", "get", "which", "go",
        "when", "make", "can", "like", "time", "just", "know", "take", "people", "into",
        "year", "your", "good", "some", "could", "them", "see", "other", "than", "then",
        "now", "look", "only", "come", "its", "over", "think", "also", "back", "after",
        "use", "two", "how", "our", "work", "first", "well", "way", "even", "new",
        "want", "because", "any", "these", "give", "day", "most", "us", "always", "move",
        "through", "light", "before", "small", "world", "still", "clear", "hand", "high", "keep",
        "last", "long", "great", "little", "own", "place", "right", "show", "turn", "under",
        "while", "word", "write", "begin", "both", "change", "close", "each", "early", "feel",
        "find", "form", "hold", "home", "house", "large", "leave", "line", "live", "mean",
        "might", "much", "must", "name", "near", "need", "never", "next", "night", "open",
        "order", "part", "play", "point", "read", "real", "run", "same", "seem", "set",
        "short", "side", "since", "sound", "start", "state", "stop", "story", "study", "such",
        "system", "tell", "thing", "three", "today", "water", "where", "young", "quiet", "focus",
        "job", "join", "jump", "judge", "jacket", "jungle", "journal", "major",
        "key", "kick", "king", "knife", "knock", "dark", "mark", "spark", "track", "kernel",
        "quick", "quite", "quote", "quest", "queen", "equal", "square", "liquid",
        "value", "voice", "view", "visit", "vivid", "river", "cover", "silver", "level", "brave",
        "box", "fix", "mix", "six", "text", "exact", "extra", "index", "pixel", "syntax",
        "zero", "zone", "size", "prize", "gaze", "maze", "frozen", "puzzle",
        "base", "basic", "blank", "block", "board", "bright", "build", "cabin",
        "pace", "page", "pair", "paper", "path", "pause", "piece", "pulse", "sharp", "scope",
        "gain", "game", "gate", "glass", "globe", "grade", "graph", "group",
        "beyond", "cycle", "layer", "style", "symbol", "window", "shadow", "follow"
    ]

    private static let russian: [String] = [
        "и", "в", "не", "на", "я", "быть", "он", "с", "что", "а",
        "по", "это", "она", "этот", "к", "но", "они", "мы", "как", "из",
        "у", "который", "то", "за", "свой", "чтобы", "весь", "год", "от", "так",
        "о", "для", "ты", "же", "все", "тот", "мочь", "вы", "человек", "такой",
        "его", "сказать", "только", "или", "еще", "бы", "себя", "один", "как", "уже",
        "время", "если", "сам", "когда", "другой", "вот", "говорить", "наш", "мой", "знать",
        "стать", "при", "день", "рука", "дело", "слово", "место", "лицо", "глаз", "жизнь",
        "работа", "дом", "мир", "город", "свет", "звук", "путь", "окно", "стол", "мысль",
        "ночь", "утро", "вечер", "зима", "лето", "ветер", "вода", "земля", "огонь", "небо",
        "быстро", "тихо", "чисто", "ровно", "точно", "ясно", "легко", "просто", "долго", "рядом",
        "писать", "читать", "видеть", "слышать", "думать", "делать", "идти", "жить", "искать", "ждать",
        "новый", "старый", "белый", "черный", "тихий", "ясный", "чистый", "ровный", "каждый", "первый",
        "жар", "жест", "кожа", "нож", "нужно", "важно", "свежий", "движение", "ближе", "должен",
        "шаг", "шум", "широкий", "решение", "пишут", "дышать", "тишина", "прошлое", "машина", "вершина",
        "вещь", "пища", "общий", "ищут", "защита", "мощь", "щедро", "площадь", "ощущение", "трещать",
        "час", "часто", "через", "число", "почта", "речь", "луч", "ключ", "встреча", "причина",
        "цена", "цель", "центр", "цвет", "улица", "кольцо", "цифра", "принцип", "граница",
        "факт", "форма", "фон", "фраза", "эффект", "график", "шрифт", "финал", "фокус",
        "этап", "экран", "эхо", "поэт", "дуэт", "эпоха", "энергия", "элемент",
        "ход", "холод", "хлеб", "воздух", "схема", "вход", "выход", "успех", "характер",
        "юг", "уют", "люди", "знают", "рисуют", "любой", "сюжет", "пользу", "всюду", "июль",
        "ядро", "язык", "яркий", "память", "порядок", "прямо", "стоять", "менять", "линия",
        "берег", "буква", "бумага", "образ", "свобода", "проба", "глубокий", "выбор",
        "объем", "подъем", "объект", "съезд", "объявить", "разъем"
    ]

    private static let german: [String] = [
        "der", "die", "und", "in", "den", "von", "zu", "das", "mit", "sich",
        "des", "auf", "für", "ist", "im", "dem", "nicht", "ein", "eine", "als",
        "auch", "es", "an", "werden", "aus", "er", "hat", "dass", "sie", "nach",
        "bei", "einer", "um", "am", "sind", "noch", "wie", "einem", "über", "einen",
        "so", "zum", "war", "haben", "nur", "oder", "aber", "vor", "zur", "bis",
        "mehr", "durch", "man", "sein", "wurde", "zeit", "jahr", "mensch", "tag", "hand",
        "wort", "haus", "welt", "licht", "ruhig", "klar", "klein", "groß", "lang", "kurz",
        "immer", "wieder", "unter", "neben", "heute", "morgen", "abend", "nacht", "wasser", "wind",
        "gehen", "sehen", "geben", "kommen", "machen", "nehmen", "finden", "bleiben", "lassen", "stehen",
        "schreiben", "lesen", "denken", "hören", "leben", "arbeiten", "spielen", "lernen", "schnell", "leise"
    ]

    private static let french: [String] = [
        "de", "la", "le", "et", "les", "des", "en", "un", "du", "une",
        "que", "est", "pour", "qui", "dans", "a", "par", "plus", "pas", "au",
        "sur", "ne", "se", "ce", "il", "sont", "avec", "tout", "mais", "ou",
        "comme", "son", "bien", "fait", "nous", "vous", "leur", "aux", "sans", "si",
        "temps", "jour", "main", "mot", "monde", "vie", "homme", "femme", "eau", "nuit",
        "matin", "soir", "terre", "vent", "feu", "ciel", "ombre", "calme", "clair", "petit",
        "grand", "jeune", "vieux", "bon", "beau", "nouveau", "seul", "toujours", "encore", "jamais",
        "avant", "après", "sous", "entre", "vers", "faire", "dire", "aller", "voir", "savoir",
        "pouvoir", "vouloir", "venir", "prendre", "donner", "parler", "lire", "écrire", "vivre", "suivre",
        "penser", "trouver", "rester", "passer", "mettre", "tenir", "attendre", "croire", "rythme", "simple"
    ]

    private static let spanish: [String] = [
        "de", "la", "que", "el", "en", "y", "a", "los", "del", "se",
        "las", "por", "un", "para", "con", "no", "una", "su", "al", "lo",
        "como", "más", "pero", "sus", "le", "ya", "o", "este", "sí", "porque",
        "esta", "entre", "cuando", "muy", "sin", "sobre", "también", "me", "hasta", "hay",
        "donde", "quien", "desde", "todo", "nos", "durante", "todos", "uno", "les", "ni",
        "tiempo", "día", "mano", "palabra", "mundo", "vida", "casa", "agua", "luz", "noche",
        "tarde", "mañana", "tierra", "viento", "cielo", "claro", "pequeño", "grande", "nuevo", "bueno",
        "siempre", "nunca", "antes", "después", "cerca", "lejos", "hacer", "decir", "ir", "ver",
        "dar", "saber", "querer", "llegar", "pasar", "deber", "poner", "parecer", "quedar", "creer",
        "hablar", "llevar", "dejar", "seguir", "encontrar", "llamar", "venir", "pensar", "salir", "volver"
    ]

    private static let italian: [String] = [
        "di", "e", "il", "la", "che", "a", "in", "un", "per", "non",
        "si", "da", "lo", "una", "con", "su", "ma", "come", "del", "al",
        "le", "più", "anche", "o", "nel", "della", "sono", "era", "questo", "se",
        "ha", "tutto", "ci", "sul", "tra", "dal", "gli", "dei", "alla", "mi",
        "tempo", "giorno", "mano", "parola", "mondo", "vita", "casa", "acqua", "luce", "notte",
        "mattina", "sera", "terra", "vento", "cielo", "chiaro", "piccolo", "grande", "nuovo", "buono",
        "sempre", "mai", "prima", "dopo", "vicino", "lontano", "fare", "dire", "andare", "vedere",
        "dare", "sapere", "volere", "potere", "dovere", "stare", "venire", "prendere", "trovare", "sentire",
        "lasciare", "parlare", "leggere", "scrivere", "vivere", "pensare", "portare", "restare", "passo", "calma"
    ]

    private static let portuguese: [String] = [
        "de", "a", "o", "que", "e", "do", "da", "em", "um", "para",
        "com", "não", "uma", "os", "no", "se", "na", "por", "mais", "as",
        "dos", "como", "mas", "ao", "ele", "das", "à", "seu", "sua", "ou",
        "quando", "muito", "nos", "já", "eu", "também", "só", "pelo", "pela", "até",
        "tempo", "dia", "mão", "palavra", "mundo", "vida", "casa", "água", "luz", "noite",
        "manhã", "tarde", "terra", "vento", "céu", "claro", "pequeno", "grande", "novo", "bom",
        "sempre", "nunca", "antes", "depois", "perto", "longe", "fazer", "dizer", "ir", "ver",
        "dar", "saber", "querer", "poder", "dever", "estar", "ter", "vir", "ficar", "passar",
        "falar", "ler", "escrever", "viver", "pensar", "achar", "deixar", "seguir", "ritmo", "foco"
    ]

    private static let polish: [String] = [
        "w", "i", "na", "z", "do", "nie", "się", "to", "o", "że",
        "a", "jest", "od", "po", "za", "jak", "co", "dla", "ale", "czy",
        "też", "już", "tylko", "tak", "tym", "go", "przez", "przy", "bez", "lub",
        "czas", "dzień", "ręka", "słowo", "świat", "życie", "dom", "woda", "światło", "noc",
        "rano", "wieczór", "ziemia", "wiatr", "niebo", "jasny", "mały", "duży", "nowy", "dobry",
        "zawsze", "nigdy", "przed", "obok", "blisko", "daleko", "robić", "mówić", "iść", "widzieć",
        "dać", "wiedzieć", "chcieć", "móc", "musieć", "być", "mieć", "brać", "pisać", "czytać",
        "myśleć", "szukać", "czekać", "zostać", "prosto", "cicho", "szybko", "równo", "krok", "rytm"
    ]

    private static let ukrainian: [String] = [
        "і", "в", "не", "на", "з", "що", "до", "це", "як", "а",
        "за", "у", "про", "але", "від", "він", "вона", "вони", "ми", "ти",
        "ви", "так", "вже", "ще", "тільки", "коли", "якщо", "щоб", "або", "бо",
        "час", "день", "рука", "слово", "світ", "життя", "дім", "вода", "світло", "ніч",
        "ранок", "вечір", "земля", "вітер", "небо", "ясний", "малий", "великий", "новий", "добрий",
        "завжди", "ніколи", "перед", "після", "поруч", "далеко", "робити", "казати", "йти", "бачити",
        "дати", "знати", "хотіти", "могти", "бути", "мати", "писати", "читати", "думати", "чекати",
        "тихо", "чисто", "рівно", "швидко", "просто", "крок", "шлях", "думка", "звук", "ритм"
    ]

    private static let turkish: [String] = [
        "ve", "bir", "bu", "da", "de", "için", "ile", "ne", "gibi", "daha",
        "çok", "var", "ben", "sen", "o", "biz", "siz", "ama", "veya", "ki",
        "her", "şey", "kadar", "sonra", "önce", "şimdi", "böyle", "nasıl", "niçin", "hem",
        "zaman", "gün", "el", "söz", "dünya", "hayat", "ev", "su", "ışık", "gece",
        "sabah", "akşam", "toprak", "rüzgar", "gök", "açık", "küçük", "büyük", "yeni", "iyi",
        "herkes", "hiç", "yakın", "uzak", "yapmak", "demek", "gitmek", "görmek", "vermek", "bilmek",
        "istemek", "olmak", "almak", "yazmak", "okumak", "düşünmek", "beklemek", "kalmak", "hızlı", "sakin",
        "temiz", "düz", "net", "basit", "yol", "ses", "adım", "renk", "an", "odak"
    ]
}
