import Foundation

/// Decides whether a question needs a camera image – as with Meta AI, a photo is only taken then.
///
/// “What is this?”, “Read this out”, “What does the sign say?”, “Take a photo” → photo.
/// “Set a timer”, “What will the weather be like?” → no photo. If Claude asks for an image anyway,
/// it triggers one itself (tool request_photo/take_photo). When in doubt, no photo.
enum VisionIntent {
    /// Whole words that imply an image (“sieh mal”, “lies vor”, “look”) – not “sieht” as in “Wie sieht das Wetter aus?” (“What's the weather like?”)
    private static let visualWords: Set<String> = [
        "sieh", "siehst", "seht", "lies", "liest", "bild", "bilder", "qr", "look", "see", "read",
        "mira", "mirá", "mire", "mirame", "miren", "lee", "leé", "lea", "imagen", "imágenes",
        "olha", "olhe", "olhar", "veja", "vê", "leia", "lê", "imagem", "imagens",
    ]

    /// Word prefixes that almost always imply an image (“schau” also matches “schaust”, “describ” matches “describe”)
    private static let visualStems = [
        "schau", "guck", "anschau", "anguck", "betracht", "lese", "vorles", "entziffer", "erkenn",
        "identifizier", "beschreib", "foto", "fotografier", "kamera", "knips",
        "schild", "etikett", "typenschild", "aufkleber", "zettel", "speisekarte", "menükarte", "verpackung",
        "display", "bildschirm", "barcode", "strichcode", "photo", "picture",
        "describe", "identif", "recogni", "camera", "snap", "label", "menu", "packag", "screen",
        "cámara", "camara", "etiquet", "letrero", "cartel", "menú", "pantalla", "envase", "código", "codigo",
        "identific", "reconoc", "descrip", "descríb",
        "descrev", "fotograf", "câmera", "rótulo", "rotulo", "placa", "letreiro", "cardápio", "cardapio",
        "embalage", "tela", "reconhe",
    ]

    /// Deictic phrases (“das hier”, “vor mir”, “this one”) – together with a question word, a request for an image
    private static let deicticPhrases = [
        "das hier", "dies hier", "der hier", "die hier", "das da", "dieses ding", "dieses teil",
        "vor mir", "in meiner hand", "hier vorne", "was ich sehe", "was ich gerade sehe",
        "this one", "this thing", "in front of me", "in my hand", "what i see", "what i'm looking at",
        "esto de acá", "esto de aca", "esto de aquí", "esto de aqui", "lo que veo", "delante de mí", "delante de mi",
        "frente a mí", "frente a mi", "en mi mano", "esto que tengo",
        "isso aqui", "isto aqui", "esse aqui", "essa aqui", "na minha frente", "na minha mão", "na minha mao",
        "o que eu vejo", "o que estou vendo", "o que eu estou vendo", "o que tô vendo",
        "você está vendo", "voce esta vendo", "você tá vendo", "voce ta vendo", "vc tá vendo", "vc ta vendo",
        "tá vendo isso", "ta vendo isso", "está vendo isso", "o que você vê", "o que voce ve",
    ]

    /// Short questions that make no sense without an image
    private static let shortVisualQuestions = [
        "was ist das", "wer ist das", "was ist dies", "was sind das", "wie heißt das", "was kostet das",
        "wie viel kostet das", "welche farbe", "welches modell", "was für ein", "was für eine",
        "wie alt ist das", "ist das echt", "kann man das essen", "what is this", "what's this",
        "who is this", "what are these", "what does this say", "how much is this", "how much does this cost",
        "what color", "which model", "what kind of", "is this real", "can i eat this",
        "qué es esto", "que es esto", "qué es eso", "que es eso", "qué son estos", "que son estos", "quién es este",
        "quien es este", "cuánto cuesta esto", "cuanto cuesta esto", "de qué color", "de que color", "qué modelo",
        "que modelo", "es real esto", "esto es real", "se puede comer esto", "qué tipo de", "que tipo de",
        "o que é isso", "o que é isto", "o que e isso", "quem é esse", "quem é essa", "quanto custa isso",
        "que cor", "qual modelo", "é de verdade", "dá pra comer", "da pra comer",
        "que luz é essa", "que luz e essa", "que luz é esta", "o que é essa", "o que e essa", "o que é esse",
        "o que e esse", "o que é aquilo", "o que e aquilo", "que símbolo é esse", "que simbolo e esse",
    ]

    static func needsImage(_ text: String) -> Bool {
        let lowered = text.lowercased()
        let words = lowered.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        if words.contains(where: { word in visualWords.contains(word) || visualStems.contains { word.hasPrefix($0) } }) {
            return true
        }
        if deicticPhrases.contains(where: { lowered.contains($0) }) { return true }
        return shortVisualQuestions.contains { phrase in
            guard let range = lowered.range(of: phrase) else { return false }
            // “Was ist das?” at the end of a sentence – not “Was ist das Wetter morgen?”
            let rest = lowered[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            return rest.isEmpty || rest.split(separator: " ").count <= 2 || phrase.hasPrefix("welch") || phrase.hasPrefix("was für") || phrase.hasPrefix("which") || phrase.hasPrefix("what color") || phrase.hasPrefix("what kind") || phrase.hasPrefix("de qué") || phrase.hasPrefix("de que") || phrase.hasPrefix("qué modelo") || phrase.hasPrefix("que modelo") || phrase.hasPrefix("qué tipo") || phrase.hasPrefix("que tipo") || phrase.hasPrefix("que cor") || phrase.hasPrefix("qual modelo")
        }
    }
}

/// “Keep watching” mode: the glasses camera stays on and every question gets a fresh image until the user says stop.
///
/// “Fica olhando”, “fica de olho”, “keep watching” → start. “Para de olhar”, “stop watching” → stop.
enum WatchCommand: Equatable {
    case start
    case stop

    /// Already normalized: lowercase, no accents
    private static let stopPhrases = [
        "para de olhar", "pare de olhar", "parar de olhar", "pode parar de olhar", "chega de olhar",
        "para de ver", "pare de ver", "para de observar", "pare de observar", "desliga a camera",
        "para de assistir", "pare de assistir", "chega de assistir",
        "stop watching", "stop looking",
    ]
    private static let startPhrases = [
        "fica olhando", "fique olhando", "continua olhando", "continue olhando", "fica de olho", "fique de olho",
        "fica vendo", "fica observando", "fique observando", "olha comigo", "vai olhando",
        // Common speech-recognition slips and synonyms
        "fico olhando", "fico vendo", "fica assistindo", "fique assistindo", "fico assistindo",
        "continua assistindo", "continue assistindo",
        "keep watching", "keep looking", "start watching",
    ]

    init?(_ text: String) {
        let normalized = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
            .lowercased()
        if Self.stopPhrases.contains(where: { normalized.contains($0) }) {
            self = .stop
        } else if Self.startPhrases.contains(where: { normalized.contains($0) }) {
            self = .start
        } else {
            return nil
        }
    }
}

/// "Registra a casa": like keep watching, but the app also sends a photo on its own every few seconds,
/// so Claude can keep an inventory of each room. The user says room names ("cozinha", "sala") along the way.
enum RecordCommand: Equatable {
    case start
    case stop

    /// Already normalized: lowercase, no accents
    private static let stopPhrases = [
        "para de registrar", "pare de registrar", "parar de registrar", "termina o registro", "terminar o registro",
        "fim do registro", "acabou o registro", "encerra o registro", "para o registro", "pare o registro",
        "stop recording",
    ]
    private static let startPhrases = [
        "registra a casa", "registre a casa", "registrar a casa", "registra tudo", "registre tudo",
        "modo registro", "comeca o registro", "comecar o registro", "inicia o registro", "faz o registro",
        "registra os comodos", "registre os comodos", "start recording",
    ]

    init?(_ text: String) {
        let normalized = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
            .lowercased()
        if Self.stopPhrases.contains(where: { normalized.contains($0) }) {
            self = .stop
        } else if Self.startPhrases.contains(where: { normalized.contains($0) }) {
            self = .start
        } else {
            return nil
        }
    }
}
