import Foundation

/// Tidy Tabs where there is no Apple Intelligence (Yor, on Windows and Linux): the groups come from rules instead of a
/// model, so nothing is downloaded and nothing leaves the computer. The answer has the model's own shape (`Proposal`), and
/// `plan` makes the same groups of it. In order: a group Today already has takes the tabs that belong to it; a subject that
/// tabs of several sites share ("Toaster"); the kind of site ("Shopping"), or the site itself when the kind has only one.
/// Fewer than two tabs make no group: they stay loose, as Arc's leftovers do.
extension TidyTabs {
    /// What a site is for. The raw value is its group's name in English, which the app translates.
    public enum SiteKind: String, CaseIterable, Sendable {
        case mail = "Mail & Calendar", documents = "Documents", development = "Development", design = "Design"
        case shopping = "Shopping", travel = "Travel", video = "Videos", music = "Music", social = "Social"
        case news = "News", reference = "Reference", search = "Searches", assistants = "AI Assistants", money = "Money"
        case games = "Games", work = "Work"
    }

    /// The groups for `tabs`, by the tabs' places. `kindName` gives a kind's group its name in the person's language.
    public static func ruleProposals(_ tabs: [Tab], existingGroups: [ExistingGroup],
                                     kindName: (SiteKind) -> String = \.rawValue) -> [Proposal] {
        let pages = tabs.prefix(maximumTabs).map(Page.init)
        var loose = Array(pages.indices)
        var out: [Proposal] = []
        func take(_ name: String, _ members: [Int]) {
            out.append(Proposal(name: name, tabs: members))
            loose.removeAll { members.contains($0) }
        }

        for group in existingGroups {
            let name = words(group.name)
            guard !name.isEmpty else { continue }
            let stems = Set(name.map(stem))
            let members = loose.filter { i in
                let page = pages[i]
                return page.site.map { key($0) == key(group.name) } == true
                    || page.kind.map { key(kindName($0)) == key(group.name) } == true
                    || stems.isSubset(of: page.stems)
            }
            if !members.isEmpty { take(group.name, members) }
        }

        while let subject = bestSubject(pages, among: loose) { take(subject.name, subject.tabs) }

        for kind in SiteKind.allCases {
            let members = loose.filter { pages[$0].kind == kind }
            // A site with a crowd of its own is a group by itself, beside what is left of its kind.
            let bySite = Dictionary(grouping: members) { pages[$0].site ?? pages[$0].host }
            for (site, own) in bySite.sorted(by: { $0.value[0] < $1.value[0] }) where own.count >= crowd || own.count == members.count {
                if own.count >= 2 { take(site, own) }
            }
            let rest = loose.filter { pages[$0].kind == kind }
            if rest.count >= 2 { take(kindName(kind), rest) }
        }

        let bySite = Dictionary(grouping: loose.filter { !pages[$0].host.isEmpty }) { pages[$0].site ?? pages[$0].host }
        for (site, own) in bySite.sorted(by: { $0.value[0] < $1.value[0] }) where own.count >= 2 { take(site, own) }
        return out
    }

    /// This many tabs of one site are a group even beside other sites of its kind.
    static let crowd = 4

    // MARK: A page as the rules see it

    struct Page {
        let host: String
        /// The site's name as people know it (`LinkGroupNames.siteName`).
        let site: String?
        let kind: SiteKind?
        /// The title's words in order, as written, without the site's own name.
        let title: [String]
        /// The words that say what the page is about, folded and in the singular.
        let stems: Set<String>

        init(_ tab: Tab) {
            var host = tab.host.lowercased()
            if host.hasPrefix("www.") { host.removeFirst(4) }
            self.host = host
            site = host.isEmpty ? nil : LinkGroupNames.siteName(url: "https://\(host)/")
            kind = TidyTabs.kind(host: host)
            let own = Set(TidyTabs.words((site ?? "") + " " + host).map(TidyTabs.stem))
            title = TidyTabs.titleWords(tab.title)
            // Mail and calendars are named after an account and a count, and a search after its words.
            stems = kind == .mail ? [] : Set(title.map(TidyTabs.stem).filter { !own.contains($0) && TidyTabs.saysSomething($0) })
        }
    }

    static func titleWords(_ title: String) -> [String] {
        title.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }

    /// A word without case, accents or a plural's s, so "Toasters" is "toaster". Never shortened below four letters.
    static func stem(_ word: String) -> String {
        let folded = key(word)
        guard folded.count > 4, folded.hasSuffix("s"), !folded.hasSuffix("ss"), !folded.hasSuffix("us"), !folded.hasSuffix("is") else { return folded }
        return String(folded.dropLast())
    }

    /// Whether a word can be a subject: not a number, not short, and not one that titles share by chance. Chinese and
    /// Japanese titles have no spaces, so a "word" there is a whole phrase and two pages that share it are about it.
    static func saysSomething(_ stem: String) -> Bool {
        guard !stem.allSatisfy(\.isNumber), !commonWords.contains(stem) else { return false }
        return stem.count >= 4 || stem.count == 3 && stem.contains(where: \.isNumber)
            || stem.unicodeScalars.contains { $0.value > 0x2E80 } && stem.count >= 2
    }

    // MARK: Subjects

    /// The word that most of the loose tabs share, across at least two sites: within one site, its own section names would
    /// win. Its name is the longest run of words, around that one, that all of them have.
    static func bestSubject(_ pages: [Page], among loose: [Int]) -> (name: String, tabs: [Int])? {
        var tabsOf: [String: [Int]] = [:]
        for i in loose { for stem in pages[i].stems { tabsOf[stem, default: []].append(i) } }
        let shared = tabsOf.filter { _, members in members.count >= 2 && Set(members.map { pages[$0].host }).count >= 2 }
        guard let best = shared.max(by: { a, b in
            // More tabs first, then the earlier ones, then the longer word: the same tabs always make the same groups.
            if a.value.count != b.value.count { return a.value.count < b.value.count }
            if a.value != b.value { return b.value.lexicographicallyPrecedes(a.value) }
            return (a.key.count, b.key) < (b.key.count, a.key)
        }) else { return nil }
        return (subjectName(best.key, titles: best.value.map { pages[$0].title }), best.value)
    }

    static func subjectName(_ stem: String, titles: [[String]]) -> String {
        guard let first = titles.first, let at = first.firstIndex(where: { TidyTabs.stem($0) == stem }) else { return stem }
        let stems = titles.map { $0.map(TidyTabs.stem) }
        func everyone(has run: ArraySlice<String>) -> Bool {
            let run = run.map(TidyTabs.stem)
            return stems.allSatisfy { title in
                title.count >= run.count && (0...(title.count - run.count)).contains { Array(title[$0..<$0 + run.count]) == run }
            }
        }
        var from = at, to = at + 1
        while to < first.count, everyone(has: first[from...to]) { to += 1 }
        while from > 0, everyone(has: first[(from - 1)..<to]) { from -= 1 }
        // "the Alps" is about the Alps, and "New York" is about New York: only small words in small letters go.
        func small(_ word: String) -> Bool { word == word.lowercased() && !word.allSatisfy(\.isNumber) && !saysSomething(TidyTabs.stem(word)) }
        while from < at, small(first[from]) { from += 1 }
        while to > at + 1, small(first[to - 1]) { to -= 1 }
        let name = first[from..<to].map { $0 == $0.lowercased() ? $0.prefix(1).uppercased() + $0.dropFirst() : $0 }.joined(separator: " ")
        return clip(name, maximumNameLength)
    }

    /// Words that many titles have and that say nothing of the subject, in the languages Cra speaks most, folded.
    static let commonWords: Set<String> = Set("""
    about account after again also amazing article available back before best better blog book browser buy cheap check \
    compare comparison complete could contact course create daily deal default detail discover discussion does download easy \
    edition email even every everything example file find first free from full get good great guide have help here home \
    homepage inbox info information inside into issue item join just know last latest learn list live login log made main make \
    more most much need new news next number offer official online only open order other over overview page part photo picture \
    plan post price product profile question read real release report result review sale search see share shop should show sign \
    simple site some start step still store story take team test than that their them then there these they thing this time \
    today top topic tutorial update user using version very video view want watch website week welcome well what when where \
    which while will with without work world year your untitled dashboard setting pull request tab error loading \
    accueil achat acheter apres article aussi autre avant avec avis bien bonne boutique cette chez comme comment \
    comparatif compte connexion dans decouvrir depuis dernier derniere elle entre etre faire forum gratuit guide homme jour \
    leur livraison livre meilleur meilleure mettre mieux mois monde nouveau nouveaute nouvelle notre offre officiel page \
    partie pour pourquoi premier prix produit quand quel quelle question recherche resultat sans selon semaine site sont sous \
    tous tout toute telecharger toutes tres votre vente veut voir \
    aber alle anmelden auch beim beste bild dein deutsch diese dieser durch ein eine einen einfach finden gegen gute haben heute \
    hier ihre jetzt kaufen kein kostenlos mehr nach neue nicht noch oder ohne preis schon seite sich sind startseite suche \
    test ueber unser unter viel vergleich video warum wenn werden wie wird zeit zum zur \
    ahora como comprar cuenta desde donde ella entre esta este gratis hasta inicio mas mejor mejores mucho nuestro nueva nuevo \
    oferta para pero porque precio primer sobre todo todos tienda usted \
    anche ancora come comprare della dello dove essere gratis migliore migliori molto nella nostro nuova nuovo ogni perche \
    prezzo prima quale quando questa questo sono tutti tutto \
    ainda aqui comprar com como conta desde ela entre esta este grati hoje inicio isso mais melhor melhores muito nossa \
    nosso nova novo para pela pelo preco quando quem sobre todos voce
    """.split(whereSeparator: { $0 == " " || $0.isNewline }).map { stem(String($0)) })

    // MARK: Kinds of site

    /// The kind of `host`, by the longest known address it ends with; nil for a site the list doesn't have.
    public static func kind(host: String) -> SiteKind? {
        var name = Substring(host.lowercased())
        if name.hasPrefix("www.") { name = name.dropFirst(4) }
        while true {
            if let kind = kinds[String(name)] { return kind }
            guard let dot = name.firstIndex(of: ".") else { return nil }
            // "amazon.fr" and "google.co.uk": a big site is one site in every country.
            let label = String(name[..<dot]), rest = name[name.index(after: dot)...]
            if rest.count <= 6, rest.split(separator: ".").allSatisfy({ $0.count <= 3 }), let kind = everywhere[label] { return kind }
            name = rest
        }
    }

    /// Sites with an address in many countries, by the name before the country.
    private static let everywhere: [String: SiteKind] = [
        "amazon": .shopping, "ebay": .shopping, "ikea": .shopping, "zalando": .shopping, "aliexpress": .shopping, "decathlon": .shopping,
        "mediamarkt": .shopping, "vinted": .shopping, "etsy": .shopping, "asos": .shopping, "google": .search, "yahoo": .search,
        "booking": .travel, "airbnb": .travel, "expedia": .travel, "tripadvisor": .travel, "skyscanner": .travel, "kayak": .travel,
        "trivago": .travel, "hotels": .travel, "blablacar": .travel, "indeed": .work,
    ]

    private static let kinds: [String: SiteKind] = {
        let lists: [(SiteKind, String)] = [
            (.mail, "mail.google.com calendar.google.com outlook.com outlook.live.com outlook.office.com outlook.office365.com "
                + "mail.proton.me calendar.proton.me mail.yahoo.com icloud.com fastmail.com app.hey.com tuta.com gmx.com gmx.net web.de "
                + "mail.zoho.com laposte.net calendly.com cal.com"),
            (.documents, "docs.google.com drive.google.com sheets.google.com slides.google.com keep.google.com notion.so notion.com "
                + "dropbox.com onedrive.live.com 1drv.ms sharepoint.com box.com evernote.com coda.io airtable.com overleaf.com "
                + "office.com quip.com craft.do smallpdf.com ilovepdf.com drive.proton.me"),
            (.development, "github.com gist.github.com githubusercontent.com github.io gitlab.com bitbucket.org codeberg.org sr.ht "
                + "stackoverflow.com stackexchange.com serverfault.com superuser.com askubuntu.com npmjs.com pypi.org crates.io docs.rs "
                + "hub.docker.com docker.com kubernetes.io developer.mozilla.org developer.apple.com developer.chrome.com "
                + "developer.android.com learn.microsoft.com readthedocs.io readthedocs.org vercel.com netlify.com cloudflare.com "
                + "console.cloud.google.com console.aws.amazon.com aws.amazon.com portal.azure.com heroku.com supabase.com "
                + "firebase.google.com codepen.io codesandbox.io stackblitz.com jsfiddle.net replit.com leetcode.com python.org "
                + "rust-lang.org go.dev swift.org nodejs.org react.dev vuejs.org svelte.dev typescriptlang.org tailwindcss.com "
                + "w3schools.com css-tricks.com dev.to caniuse.com localhost php.net laravel.com sentry.io"),
            (.design, "figma.com dribbble.com behance.net canva.com sketch.com framer.com webflow.com unsplash.com pexels.com "
                + "fonts.google.com coolors.co awwwards.com mobbin.com adobe.com excalidraw.com miro.com spline.design"),
            (.shopping, "walmart.com target.com bestbuy.com costco.com newegg.com homedepot.com lowes.com wayfair.com shein.com temu.com "
                + "alibaba.com fnac.com cdiscount.com darty.com leboncoin.fr boulanger.com leroymerlin.fr rakuten.com otto.de kleinanzeigen.de "
                + "idealo.de mercadolibre.com mercadolivre.com.br elcorteingles.es pccomponentes.com ldlc.com backmarket.com backmarket.fr "
                + "bol.com coolblue.nl allegro.pl nike.com adidas.com uniqlo.com zara.com hm.com apple.com wirecutter.com"),
            (.travel, "maps.google.com airfrance.fr airfrance.com lufthansa.com ryanair.com easyjet.com britishairways.com delta.com "
                + "united.com aa.com sncf-connect.com thetrainline.com bahn.de trenitalia.com renfe.com hostelworld.com vrbo.com agoda.com "
                + "lonelyplanet.com rome2rio.com flightradar24.com omio.com ouigo.com eurostar.com uber.com openstreetmap.org"),
            (.video, "youtube.com youtu.be netflix.com disneyplus.com primevideo.com hulu.com max.com hbomax.com twitch.tv vimeo.com "
                + "dailymotion.com crunchyroll.com tv.apple.com paramountplus.com peacocktv.com arte.tv france.tv tf1.fr canalplus.com "
                + "molotov.tv plex.tv imdb.com letterboxd.com allocine.fr justwatch.com rottentomatoes.com ardmediathek.de zdf.de"),
            (.music, "spotify.com music.youtube.com music.apple.com deezer.com soundcloud.com tidal.com bandcamp.com qobuz.com genius.com "
                + "last.fm discogs.com music.amazon.com"),
            (.social, "x.com twitter.com facebook.com instagram.com reddit.com tiktok.com linkedin.com pinterest.com threads.net "
                + "threads.com bsky.app mastodon.social tumblr.com snapchat.com discord.com web.whatsapp.com whatsapp.com messenger.com "
                + "web.telegram.org telegram.org quora.com vk.com news.ycombinator.com producthunt.com"),
            (.news, "nytimes.com washingtonpost.com theguardian.com bbc.com bbc.co.uk cnn.com reuters.com apnews.com bloomberg.com wsj.com "
                + "ft.com economist.com theverge.com techcrunch.com arstechnica.com wired.com engadget.com news.google.com lemonde.fr "
                + "lefigaro.fr liberation.fr leparisien.fr lequipe.fr franceinfo.fr francetvinfo.fr 20minutes.fr ouest-france.fr bfmtv.com "
                + "mediapart.fr numerama.com spiegel.de zeit.de faz.net sueddeutsche.de bild.de tagesschau.de heise.de elpais.com "
                + "elmundo.es marca.com corriere.it repubblica.it lastampa.it globo.com uol.com.br folha.uol.com.br medium.com substack.com "
                + "npr.org forbes.com politico.com axios.com"),
            (.reference, "wikipedia.org wiktionary.org wikidata.org britannica.com merriam-webster.com dictionary.com larousse.fr "
                + "wordreference.com linguee.com linguee.fr deepl.com translate.google.com archive.org scholar.google.com arxiv.org "
                + "jstor.org wolframalpha.com khanacademy.org coursera.org udemy.com edx.org duolingo.com openclassrooms.com quizlet.com"),
            (.search, "bing.com duckduckgo.com search.brave.com kagi.com ecosia.org startpage.com qwant.com yandex.com baidu.com"),
            (.assistants, "chatgpt.com chat.openai.com claude.ai gemini.google.com perplexity.ai copilot.microsoft.com chat.mistral.ai "
                + "poe.com huggingface.co grok.com chat.deepseek.com aistudio.google.com notebooklm.google.com"),
            (.money, "paypal.com stripe.com wise.com revolut.com coinbase.com binance.com tradingview.com finance.yahoo.com "
                + "boursorama.com boursobank.com n26.com fidelity.com robinhood.com chase.com impots.gouv.fr"),
            (.games, "store.steampowered.com steamcommunity.com steampowered.com epicgames.com gog.com itch.io roblox.com chess.com "
                + "lichess.org ign.com jeuxvideo.com gamespot.com playstation.com xbox.com nintendo.com instant-gaming.com"),
            (.work, "slack.com asana.com trello.com atlassian.net linear.app clickup.com monday.com basecamp.com zoom.us meet.google.com "
                + "teams.microsoft.com teams.live.com hubspot.com salesforce.com zendesk.com intercom.com"),
        ]
        var out: [String: SiteKind] = [:]
        for (kind, hosts) in lists { for host in hosts.split(separator: " ") { out[String(host)] = kind } }
        return out
    }()
}
