import Foundation
import os.log

private let logger = Logger(subsystem: "com.abhinav.oracle", category: "ExternalTTS")

enum ExternalTTSError: Error, LocalizedError {
    case invalidBaseURL
    case noText
    case requestFailed(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "The configured TTS API Base URL is invalid."
        case .noText:
            return "No text provided for speech synthesis."
        case .requestFailed(let msg):
            return "TTS API error: \(msg)"
        case .invalidResponse:
            return "Invalid response from TTS API."
        }
    }
}

struct TTSVoice: Identifiable, Codable, Hashable {
    var id: String { shortName }
    let name: String?
    let shortName: String
    let gender: String
    let locale: String
    
    // Dynamic computed properties
    var flag: String {
        let components = locale.split(separator: "-")
        guard components.count > 1 else { return "🌐" }
        let region = components[1].uppercased()
        
        var flagEmoji = ""
        for char in region.unicodeScalars {
            guard let scalar = UnicodeScalar(127397 + char.value) else { continue }
            flagEmoji.append(String(scalar))
        }
        if flagEmoji.count != 2 { return "🌐" }
        return flagEmoji
    }
    
    var localizedLanguage: String {
        let components = locale.split(separator: "-")
        guard !components.isEmpty else { return "Unknown Language" }
        let langCode = String(components[0])
        let nsLocale = Locale(identifier: Locale.preferredLanguages.first ?? "en")
        return nsLocale.localizedString(forLanguageCode: langCode)?.capitalized ?? langCode.uppercased()
    }
    
    var localizedCountry: String {
        let components = locale.split(separator: "-")
        guard components.count > 1 else { return "" }
        let regionCode = String(components[1])
        let nsLocale = Locale(identifier: Locale.preferredLanguages.first ?? "en")
        return nsLocale.localizedString(forRegionCode: regionCode) ?? regionCode.uppercased()
    }
    
    var description: String {
        var parts: [String] = []
        let lang = localizedLanguage
        let country = localizedCountry
        if !country.isEmpty {
            parts.append("\(lang) (\(country))")
        } else {
            parts.append(lang)
        }
        parts.append(gender)
        return parts.joined(separator: " · ")
    }

    enum CodingKeys: String, CodingKey {
        case name = "Name"
        case shortName = "ShortName"
        case gender = "Gender"
        case locale = "Locale"
        
        case nameLower = "name"
        case shortNameLower = "shortName"
        case genderLower = "gender"
        case localeLower = "locale"
    }
    
    init(name: String?, shortName: String, gender: String, locale: String) {
        self.name = name
        self.shortName = shortName
        self.gender = gender
        self.locale = locale
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? container.decodeIfPresent(String.self, forKey: .nameLower)
        
        self.shortName = try container.decodeIfPresent(String.self, forKey: .shortName)
            ?? container.decodeIfPresent(String.self, forKey: .shortNameLower)
            ?? ""
            
        self.gender = try container.decodeIfPresent(String.self, forKey: .gender)
            ?? container.decodeIfPresent(String.self, forKey: .genderLower)
            ?? "Unknown"
            
        self.locale = try container.decodeIfPresent(String.self, forKey: .locale)
            ?? container.decodeIfPresent(String.self, forKey: .localeLower)
            ?? ""
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(shortName, forKey: .shortName)
        try container.encode(gender, forKey: .gender)
        try container.encode(locale, forKey: .locale)
    }
}

struct TTSSpeechRequest: Encodable {
    let model: String
    let input: String
    let voice: String
    let responseFormat: String = "mp3"
    let speed: Float

    enum CodingKeys: String, CodingKey {
        case model
        case input
        case voice
        case responseFormat = "response_format"
        case speed
    }
}

struct ExternalTTSService {
    static func synthesize(
        text: String,
        baseURL: String,
        apiKey: String?,
        voice: String,
        speed: Float
    ) async throws -> Data {
        guard !text.isEmpty else {
            throw ExternalTTSError.noText
        }

        var baseURLString = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !baseURLString.isEmpty else {
            throw ExternalTTSError.invalidBaseURL
        }

        if baseURLString.hasSuffix("/") {
            baseURLString.removeLast()
        }

        guard let url = URL(string: "\(baseURLString)/audio/speech") else {
            throw ExternalTTSError.invalidBaseURL
        }

        let requestBody = TTSSpeechRequest(
            model: "tts-1",
            input: text,
            voice: voice,
            speed: speed
        )

        let bodyData = try JSONEncoder().encode(requestBody)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if let apiKey = apiKey, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        
        request.httpBody = bodyData

        logger.info("Starting self-hosted openai-edge-tts API synthesis at \(url.absoluteString) with voice \(voice)")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ExternalTTSError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw ExternalTTSError.requestFailed("HTTP \(httpResponse.statusCode): \(body)")
        }

        logger.info("Self-hosted API TTS synthesis completed successfully, received \(data.count) bytes")
        return data
    }

    static func fetchVoices(baseURL: String) async throws -> [TTSVoice] {
        var baseURLString = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !baseURLString.isEmpty else {
            throw ExternalTTSError.invalidBaseURL
        }
        if baseURLString.hasSuffix("/") {
            baseURLString.removeLast()
        }
        
        // Try multiple endpoints in order
        let endpoints = ["/v1/voices/all", "/voices/all", "/v1/voices", "/voices"]
        
        for endpoint in endpoints {
            guard let url = URL(string: "\(baseURLString)\(endpoint)") else { continue }
            logger.info("Attempting to fetch voices from \(url.absoluteString)...")
            
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 5.0
            
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
                    continue
                }
                
                // Try decoding as flat array
                if let voices = try? JSONDecoder().decode([TTSVoice].self, from: data), !voices.isEmpty {
                    logger.info("Successfully loaded \(voices.count) voices as a flat array from \(endpoint)")
                    return voices.sorted(by: { $0.shortName < $1.shortName })
                }
                
                // Try decoding as keyed dictionary e.g. {"voices": [...]}
                struct KeyedVoices: Decodable {
                    let voices: [TTSVoice]
                }
                if let keyed = try? JSONDecoder().decode(KeyedVoices.self, from: data), !keyed.voices.isEmpty {
                    logger.info("Successfully loaded \(keyed.voices.count) voices from keyed dictionary from \(endpoint)")
                    return keyed.voices.sorted(by: { $0.shortName < $1.shortName })
                }
            } catch {
                logger.warning("Failed to fetch voices from \(endpoint): \(error.localizedDescription)")
            }
        }
        
        throw ExternalTTSError.invalidResponse
    }

    private static let fallbackPairs: [(String, String)] = [
        ("af-ZA-AdriNeural", "Female"),
        ("af-ZA-WillemNeural", "Male"),
        ("sq-AL-AnilaNeural", "Female"),
        ("sq-AL-IlirNeural", "Male"),
        ("am-ET-AmehaNeural", "Male"),
        ("am-ET-MekdesNeural", "Female"),
        ("ar-DZ-AminaNeural", "Female"),
        ("ar-DZ-IsmaelNeural", "Male"),
        ("ar-BH-AliNeural", "Male"),
        ("ar-BH-LailaNeural", "Female"),
        ("ar-EG-SalmaNeural", "Female"),
        ("ar-EG-ShakirNeural", "Male"),
        ("ar-IQ-BasselNeural", "Male"),
        ("ar-IQ-RanaNeural", "Female"),
        ("ar-JO-SanaNeural", "Female"),
        ("ar-JO-TaimNeural", "Male"),
        ("ar-KW-FahedNeural", "Male"),
        ("ar-KW-NouraNeural", "Female"),
        ("ar-LB-LaylaNeural", "Female"),
        ("ar-LB-RamiNeural", "Male"),
        ("ar-LY-ImanNeural", "Female"),
        ("ar-LY-OmarNeural", "Male"),
        ("ar-MA-JamalNeural", "Male"),
        ("ar-MA-MounaNeural", "Female"),
        ("ar-OM-AbdullahNeural", "Male"),
        ("ar-OM-AyshaNeural", "Female"),
        ("ar-QA-AmalNeural", "Female"),
        ("ar-QA-MoazNeural", "Male"),
        ("ar-SA-HamedNeural", "Male"),
        ("ar-SA-ZariyahNeural", "Female"),
        ("ar-SY-AmanyNeural", "Female"),
        ("ar-SY-LaithNeural", "Male"),
        ("ar-TN-HediNeural", "Male"),
        ("ar-TN-ReemNeural", "Female"),
        ("ar-AE-FatimaNeural", "Female"),
        ("ar-AE-HamdanNeural", "Male"),
        ("ar-YE-MaryamNeural", "Female"),
        ("ar-YE-SalehNeural", "Male"),
        ("az-AZ-BabekNeural", "Male"),
        ("az-AZ-BanuNeural", "Female"),
        ("bn-BD-NabanitaNeural", "Female"),
        ("bn-BD-PradeepNeural", "Male"),
        ("bn-IN-BashkarNeural", "Male"),
        ("bn-IN-TanishaaNeural", "Female"),
        ("bs-BA-VesnaNeural", "Female"),
        ("bs-BA-GoranNeural", "Male"),
        ("bg-BG-BorislavNeural", "Male"),
        ("bg-BG-KalinaNeural", "Female"),
        ("my-MM-NilarNeural", "Female"),
        ("my-MM-ThihaNeural", "Male"),
        ("ca-ES-EnricNeural", "Male"),
        ("ca-ES-JoanaNeural", "Female"),
        ("zh-HK-HiuGaaiNeural", "Female"),
        ("zh-HK-HiuMaanNeural", "Female"),
        ("zh-HK-WanLungNeural", "Male"),
        ("zh-CN-XiaoxiaoNeural", "Female"),
        ("zh-CN-XiaoyiNeural", "Female"),
        ("zh-CN-YunjianNeural", "Male"),
        ("zh-CN-YunxiNeural", "Male"),
        ("zh-CN-YunxiaNeural", "Male"),
        ("zh-CN-YunyangNeural", "Male"),
        ("zh-CN-liaoning-XiaobeiNeural", "Female"),
        ("zh-TW-HsiaoChenNeural", "Female"),
        ("zh-TW-YunJheNeural", "Male"),
        ("zh-TW-HsiaoYuNeural", "Female"),
        ("zh-CN-shaanxi-XiaoniNeural", "Female"),
        ("hr-HR-GabrijelaNeural", "Female"),
        ("hr-HR-SreckoNeural", "Male"),
        ("cs-CZ-AntoninNeural", "Male"),
        ("cs-CZ-VlastaNeural", "Female"),
        ("da-DK-ChristelNeural", "Female"),
        ("da-DK-JeppeNeural", "Male"),
        ("nl-BE-ArnaudNeural", "Male"),
        ("nl-BE-DenaNeural", "Female"),
        ("nl-NL-ColetteNeural", "Female"),
        ("nl-NL-FennaNeural", "Female"),
        ("nl-NL-MaartenNeural", "Male"),
        ("en-AU-WilliamMultilingualNeural", "Male"),
        ("en-AU-NatashaNeural", "Female"),
        ("en-CA-ClaraNeural", "Female"),
        ("en-CA-LiamNeural", "Male"),
        ("en-HK-YanNeural", "Female"),
        ("en-HK-SamNeural", "Male"),
        ("en-IN-NeerjaExpressiveNeural", "Female"),
        ("en-IN-NeerjaNeural", "Female"),
        ("en-IN-PrabhatNeural", "Male"),
        ("en-IE-ConnorNeural", "Male"),
        ("en-IE-EmilyNeural", "Female"),
        ("en-KE-AsiliaNeural", "Female"),
        ("en-KE-ChilembaNeural", "Male"),
        ("en-NZ-MitchellNeural", "Male"),
        ("en-NZ-MollyNeural", "Female"),
        ("en-NG-AbeoNeural", "Male"),
        ("en-NG-EzinneNeural", "Female"),
        ("en-PH-JamesNeural", "Male"),
        ("en-PH-RosaNeural", "Female"),
        ("en-US-AvaNeural", "Female"),
        ("en-US-AndrewNeural", "Male"),
        ("en-US-EmmaNeural", "Female"),
        ("en-US-BrianNeural", "Male"),
        ("en-SG-LunaNeural", "Female"),
        ("en-SG-WayneNeural", "Male"),
        ("en-ZA-LeahNeural", "Female"),
        ("en-ZA-LukeNeural", "Male"),
        ("en-TZ-ElimuNeural", "Male"),
        ("en-TZ-ImaniNeural", "Female"),
        ("en-GB-LibbyNeural", "Female"),
        ("en-GB-MaisieNeural", "Female"),
        ("en-GB-RyanNeural", "Male"),
        ("en-GB-SoniaNeural", "Female"),
        ("en-GB-ThomasNeural", "Male"),
        ("en-US-AnaNeural", "Female"),
        ("en-US-AndrewMultilingualNeural", "Male"),
        ("en-US-AriaNeural", "Female"),
        ("en-US-AvaMultilingualNeural", "Female"),
        ("en-US-BrianMultilingualNeural", "Male"),
        ("en-US-ChristopherNeural", "Male"),
        ("en-US-EmmaMultilingualNeural", "Female"),
        ("en-US-EricNeural", "Male"),
        ("en-US-GuyNeural", "Male"),
        ("en-US-JennyNeural", "Female"),
        ("en-US-MichelleNeural", "Female"),
        ("en-US-RogerNeural", "Male"),
        ("en-US-SteffanNeural", "Male"),
        ("et-EE-AnuNeural", "Female"),
        ("et-EE-KertNeural", "Male"),
        ("fil-PH-AngeloNeural", "Male"),
        ("fil-PH-BlessicaNeural", "Female"),
        ("fi-FI-HarriNeural", "Male"),
        ("fi-FI-NooraNeural", "Female"),
        ("fr-BE-CharlineNeural", "Female"),
        ("fr-BE-GerardNeural", "Male"),
        ("fr-CA-ThierryNeural", "Male"),
        ("fr-CA-AntoineNeural", "Male"),
        ("fr-CA-JeanNeural", "Male"),
        ("fr-CA-SylvieNeural", "Female"),
        ("fr-FR-VivienneMultilingualNeural", "Female"),
        ("fr-FR-RemyMultilingualNeural", "Male"),
        ("fr-FR-DeniseNeural", "Female"),
        ("fr-FR-EloiseNeural", "Female"),
        ("fr-FR-HenriNeural", "Male"),
        ("fr-CH-ArianeNeural", "Female"),
        ("fr-CH-FabriceNeural", "Male"),
        ("gl-ES-RoiNeural", "Male"),
        ("gl-ES-SabelaNeural", "Female"),
        ("ka-GE-EkaNeural", "Female"),
        ("ka-GE-GiorgiNeural", "Male"),
        ("de-AT-IngridNeural", "Female"),
        ("de-AT-JonasNeural", "Male"),
        ("de-DE-SeraphinaMultilingualNeural", "Female"),
        ("de-DE-FlorianMultilingualNeural", "Male"),
        ("de-DE-AmalaNeural", "Female"),
        ("de-DE-ConradNeural", "Male"),
        ("de-DE-KatjaNeural", "Female"),
        ("de-DE-KillianNeural", "Male"),
        ("de-CH-JanNeural", "Male"),
        ("de-CH-LeniNeural", "Female"),
        ("el-GR-AthinaNeural", "Female"),
        ("el-GR-NestorasNeural", "Male"),
        ("gu-IN-DhwaniNeural", "Female"),
        ("gu-IN-NiranjanNeural", "Male"),
        ("he-IL-AvriNeural", "Male"),
        ("he-IL-HilaNeural", "Female"),
        ("hi-IN-MadhurNeural", "Male"),
        ("hi-IN-SwaraNeural", "Female"),
        ("hu-HU-NoemiNeural", "Female"),
        ("hu-HU-TamasNeural", "Male"),
        ("is-IS-GudrunNeural", "Female"),
        ("is-IS-GunnarNeural", "Male"),
        ("id-ID-ArdiNeural", "Male"),
        ("id-ID-GadisNeural", "Female"),
        ("iu-Latn-CA-SiqiniqNeural", "Female"),
        ("iu-Latn-CA-TaqqiqNeural", "Male"),
        ("iu-Cans-CA-SiqiniqNeural", "Female"),
        ("iu-Cans-CA-TaqqiqNeural", "Male"),
        ("ga-IE-ColmNeural", "Male"),
        ("ga-IE-OrlaNeural", "Female"),
        ("it-IT-GiuseppeMultilingualNeural", "Male"),
        ("it-IT-DiegoNeural", "Male"),
        ("it-IT-ElsaNeural", "Female"),
        ("it-IT-IsabellaNeural", "Female"),
        ("ja-JP-KeitaNeural", "Male"),
        ("ja-JP-NanamiNeural", "Female"),
        ("jv-ID-DimasNeural", "Male"),
        ("jv-ID-SitiNeural", "Female"),
        ("kn-IN-GaganNeural", "Male"),
        ("kn-IN-SapnaNeural", "Female"),
        ("kk-KZ-AigulNeural", "Female"),
        ("kk-KZ-DauletNeural", "Male"),
        ("km-KH-PisethNeural", "Male"),
        ("km-KH-SreymomNeural", "Female"),
        ("ko-KR-HyunsuMultilingualNeural", "Male"),
        ("ko-KR-InJoonNeural", "Male"),
        ("ko-KR-SunHiNeural", "Female"),
        ("lo-LA-ChanthavongNeural", "Male"),
        ("lo-LA-KeomanyNeural", "Female"),
        ("lv-LV-EveritaNeural", "Female"),
        ("lv-LV-NilsNeural", "Male"),
        ("lt-LT-LeonasNeural", "Male"),
        ("lt-LT-OnaNeural", "Female"),
        ("mk-MK-AleksandarNeural", "Male"),
        ("mk-MK-MarijaNeural", "Female"),
        ("ms-MY-OsmanNeural", "Male"),
        ("ms-MY-YasminNeural", "Female"),
        ("ml-IN-MidhunNeural", "Male"),
        ("ml-IN-SobhanaNeural", "Female"),
        ("mt-MT-GraceNeural", "Female"),
        ("mt-MT-JosephNeural", "Male"),
        ("mr-IN-AarohiNeural", "Female"),
        ("mr-IN-ManoharNeural", "Male"),
        ("mn-MN-BataaNeural", "Male"),
        ("mn-MN-YesuiNeural", "Female"),
        ("ne-NP-HemkalaNeural", "Female"),
        ("ne-NP-SagarNeural", "Male"),
        ("nb-NO-FinnNeural", "Male"),
        ("nb-NO-PernilleNeural", "Female"),
        ("ps-AF-GulNawazNeural", "Male"),
        ("ps-AF-LatifaNeural", "Female"),
        ("fa-IR-DilaraNeural", "Female"),
        ("fa-IR-FaridNeural", "Male"),
        ("pl-PL-MarekNeural", "Male"),
        ("pl-PL-ZofiaNeural", "Female"),
        ("pt-BR-ThalitaMultilingualNeural", "Female"),
        ("pt-BR-AntonioNeural", "Male"),
        ("pt-BR-FranciscaNeural", "Female"),
        ("pt-PT-DuarteNeural", "Male"),
        ("pt-PT-RaquelNeural", "Female"),
        ("ro-RO-AlinaNeural", "Female"),
        ("ro-RO-EmilNeural", "Male"),
        ("ru-RU-DmitryNeural", "Male"),
        ("ru-RU-SvetlanaNeural", "Female"),
        ("sr-RS-NicholasNeural", "Male"),
        ("sr-RS-SophieNeural", "Female"),
        ("si-LK-SameeraNeural", "Male"),
        ("si-LK-ThiliniNeural", "Female"),
        ("sk-SK-LukasNeural", "Male"),
        ("sk-SK-ViktoriaNeural", "Female"),
        ("sl-SI-PetraNeural", "Female"),
        ("sl-SI-RokNeural", "Male"),
        ("so-SO-MuuseNeural", "Male"),
        ("so-SO-UbaxNeural", "Female"),
        ("es-AR-ElenaNeural", "Female"),
        ("es-AR-TomasNeural", "Male"),
        ("es-BO-MarceloNeural", "Male"),
        ("es-BO-SofiaNeural", "Female"),
        ("es-CL-CatalinaNeural", "Female"),
        ("es-CL-LorenzoNeural", "Male"),
        ("es-CO-GonzaloNeural", "Male"),
        ("es-CO-SalomeNeural", "Female"),
        ("es-ES-XimenaNeural", "Female"),
        ("es-CR-JuanNeural", "Male"),
        ("es-CR-MariaNeural", "Female"),
        ("es-CU-BelkysNeural", "Female"),
        ("es-CU-ManuelNeural", "Male"),
        ("es-DO-EmilioNeural", "Male"),
        ("es-DO-RamonaNeural", "Female"),
        ("es-EC-AndreaNeural", "Female"),
        ("es-EC-LuisNeural", "Male"),
        ("es-SV-LorenaNeural", "Female"),
        ("es-SV-RodrigoNeural", "Male"),
        ("es-GQ-JavierNeural", "Male"),
        ("es-GQ-TeresaNeural", "Female"),
        ("es-GT-AndresNeural", "Male"),
        ("es-GT-MartaNeural", "Female"),
        ("es-HN-CarlosNeural", "Male"),
        ("es-HN-KarlaNeural", "Female"),
        ("es-MX-DaliaNeural", "Female"),
        ("es-MX-JorgeNeural", "Male"),
        ("es-NI-FedericoNeural", "Male"),
        ("es-NI-YolandaNeural", "Female"),
        ("es-PA-MargaritaNeural", "Female"),
        ("es-PA-RobertoNeural", "Male"),
        ("es-PY-MarioNeural", "Male"),
        ("es-PY-TaniaNeural", "Female"),
        ("es-PE-AlexNeural", "Male"),
        ("es-PE-CamilaNeural", "Female"),
        ("es-PR-KarinaNeural", "Female"),
        ("es-PR-VictorNeural", "Male"),
        ("es-ES-AlvaroNeural", "Male"),
        ("es-ES-ElviraNeural", "Female"),
        ("es-US-AlonsoNeural", "Male"),
        ("es-US-PalomaNeural", "Female"),
        ("es-UY-MateoNeural", "Male"),
        ("es-UY-ValentinaNeural", "Female"),
        ("es-VE-PaolaNeural", "Female"),
        ("es-VE-SebastianNeural", "Male"),
        ("su-ID-JajangNeural", "Male"),
        ("su-ID-TutiNeural", "Female"),
        ("sw-KE-RafikiNeural", "Male"),
        ("sw-KE-ZuriNeural", "Female"),
        ("sw-TZ-DaudiNeural", "Male"),
        ("sw-TZ-RehemaNeural", "Female"),
        ("sv-SE-MattiasNeural", "Male"),
        ("sv-SE-SofieNeural", "Female"),
        ("ta-IN-PallaviNeural", "Female"),
        ("ta-IN-ValluvarNeural", "Male"),
        ("ta-MY-KaniNeural", "Female"),
        ("ta-MY-SuryaNeural", "Male"),
        ("ta-SG-AnbuNeural", "Male"),
        ("ta-SG-VenbaNeural", "Female"),
        ("ta-LK-KumarNeural", "Male"),
        ("ta-LK-SaranyaNeural", "Female"),
        ("te-IN-MohanNeural", "Male"),
        ("te-IN-ShrutiNeural", "Female"),
        ("th-TH-NiwatNeural", "Male"),
        ("th-TH-PremwadeeNeural", "Female"),
        ("tr-TR-EmelNeural", "Female"),
        ("tr-TR-AhmetNeural", "Male"),
        ("uk-UA-OstapNeural", "Male"),
        ("uk-UA-PolinaNeural", "Female"),
        ("ur-IN-GulNeural", "Female"),
        ("ur-IN-SalmanNeural", "Male"),
        ("ur-PK-AsadNeural", "Male"),
        ("ur-PK-UzmaNeural", "Female"),
        ("uz-UZ-MadinaNeural", "Female"),
        ("uz-UZ-SardorNeural", "Male"),
        ("vi-VN-HoaiMyNeural", "Female"),
        ("vi-VN-NamMinhNeural", "Male"),
        ("cy-GB-AledNeural", "Male"),
        ("cy-GB-NiaNeural", "Female"),
        ("zu-ZA-ThandoNeural", "Female"),
        ("zu-ZA-ThembaNeural", "Male")
    ]

    static var fallbackVoices: [TTSVoice] {
        fallbackPairs.map { shortName, gender in
            let locale = extractLocale(from: shortName)
            return TTSVoice(name: shortName, shortName: shortName, gender: gender, locale: locale)
        }
    }

    private static func extractLocale(from shortName: String) -> String {
        let parts = shortName.split(separator: "-")
        if parts.count >= 2 {
            return "\(parts[0])-\(parts[1])"
        }
        return "en-US"
    }
}
