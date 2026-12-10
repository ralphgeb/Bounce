import Foundation

/// The words, in English and Japanese. `L.t("feed")`; `L.t("days", 3)` fills in numbers.
@MainActor
enum L {
    static func t(_ key: String, _ args: CVarArg...) -> String {
        let pair = table[key] ?? items[key] ?? (key, key)
        let s = Prefs.shared.isJapanese ? pair.1 : pair.0
        return args.isEmpty ? s : String(format: s, arguments: args)
    }

    static func species(_ s: Species) -> String { t("sp." + s.rawValue) }
    static func stage(_ s: Stage) -> String { t("st." + s.rawValue) }

    static let table: [String: (String, String)] = [
        // Animals and stages
        "sp.cat": ("Cat", "ねこ"), "sp.rabbit": ("Rabbit", "うさぎ"), "sp.dog": ("Dog", "いぬ"),
        "sp.bear": ("Bear", "くま"), "sp.chick": ("Chick", "ひよこ"), "sp.fox": ("Fox", "きつね"), "sp.penguin": ("Penguin", "ペンギン"), "sp.unicorn": ("Unicorn", "ユニコーン"),
        "st.egg": ("Egg", "たまご"), "st.baby": ("Baby", "ベビー"), "st.child": ("Child", "こども"),
        "st.teen": ("Teen", "ヤング"), "st.adult": ("Adult", "おとな"), "st.senior": ("Senior", "シニア"),

        // Home
        "gen": ("GEN.%d", "%dだいめ"), "day": ("DAY %d", "%dにちめ"),
        "days": ("%d days", "%d日"), "day1": ("1 day", "1日"), "hours": ("%d hours", "%d時間"),
        "care": ("Care", "おせわ"), "hunger": ("Hunger", "おなか"), "happy": ("Happy", "ごきげん"),
        "energy": ("Energy", "げんき"), "clean": ("Clean", "きれい"), "health": ("Health", "けんこう"),
        "discipline": ("Discipline", "しつけ"), "weight": ("Weight", "たいじゅう"), "mistakes": ("Care mistakes", "おせわミス"),
        "age": ("Days alive", "いきた日"), "steps": ("Steps today", "きょうの歩数"), "coins": ("Coins", "コイン"),

        // Status
        "ok": ("Ok", "げんき"), "hungry": ("Hungry", "おなかすいた"), "sad": ("Bored", "たいくつ"),
        "sleepy": ("Sleepy", "ねむい"), "asleep": ("Asleep", "おやすみ中"), "dirty": ("Dirty", "よごれてる"),
        "sick": ("Sick", "びょうき"), "lonely": ("Lonely", "さみしい"), "tantrum": ("Naughty", "わがまま"),
        "weak": ("Weak", "よわってる"), "egg_status": ("Warming", "あたためちゅう"),

        // Actions
        "feed": ("Feed", "ごはん"), "play": ("Play", "あそぶ"), "wash": ("Clean", "おそうじ"),
        "light": ("Light", "でんき"), "medicine": ("Medicine", "くすり"), "scold": ("Scold", "しかる"),
        "walk": ("Walk", "おさんぽ"), "shop": ("Shop", "おみせ"), "pet": ("Pet", "なでる"),
        "meal": ("Meal", "ごはん"), "snack": ("Snack", "おやつ"),
        "meal_line": ("Fills hunger. +1g", "おなかがいっぱいに。+1g"),
        "snack_line": ("Cheers up. +2g", "ごきげんに。+2g"),

        // Reactions
        "full": ("Not hungry!", "おなかいっぱい！"), "yum": ("Yum!", "おいしい！"), "sparkly": ("Sparkly clean!", "ピカピカ！"),
        "no_need": ("Nothing to clean", "きれいだよ"), "better": ("Feeling better", "なおってきた"),
        "not_sick": ("Not sick: yuck!", "びょうきじゃないよ…"), "good_tama": ("Good now!", "いい子になった！"),
        "why": ("Why? :(", "どうして？"), "zzz": ("Zzz…", "スヤスヤ…"), "awake": ("Morning!", "おはよう！"),
        "lights_on": ("Lights on", "でんきをつけた"), "lights_off": ("Lights off", "でんきをけした"),
        "sleeping_now": ("Shh, asleep", "しーっ、ねてるよ"), "pet_happy": ("Purr", "うれしい"),

        // Events
        "hatched": ("It's a %@!", "%@がうまれた！"), "evolved": ("Now: %@!", "%@になった！"),
        "name_title": ("Name your pet", "なまえをつけよう"), "name_ok": ("That's it", "けってい"),
        "died_title": ("%@ has gone to the stars", "%@はおほしさまになった"),
        "died_line": ("Lived %@ · Gen. %d", "%@いきた · %dだいめ"),
        "new_egg": ("A new egg", "あたらしいたまご"),
        "cause.hunger": ("from hunger", "おなかがすいて"), "cause.sick": ("from illness", "びょうきで"),
        "cause.sad": ("from sadness", "さみしくて"), "cause.age": ("of old age, peacefully", "じゅみょうで、おだやかに"),
        "cause.dirty": ("from neglect", "おせわされなくて"),
        "level_up": ("Evolved!", "しんか！"),
        "best": ("Best: %@", "さいこう：%@"),
        "journey": ("%@'s journey", "%@のものがたり"), "j.day": ("DAY %d", "%dにちめ"),
        "j.hatched": ("Hatched from the egg: a %@!", "たまごから%@がうまれた！"),
        "j.named": ("Named %@", "なまえは%@"),
        "j.evolved": ("Grew up: %@", "%@になった"),
        "j.sick": ("Caught a cold", "かぜをひいた"), "j.cured": ("Better again", "げんきになった"),
        "j.visit": ("%@ came to play", "%@があそびにきた"),
        "j.walk": ("A 10,000-step walk together", "いっしょに10,000歩あるいた"),
        "form_star": ("Great care made it a star!", "おせわがよくてスターになった！"),
        "form_scruffy": ("A bit scruffy… more care next time", "ちょっとボサボサ…つぎはもっとおせわを"),
        // Friends: codes and looking after a pet together
        "tab_visit": ("Play dates", "あそびにいく"), "tab_together": ("Together", "いっしょにそだてる"),
        "my_code": ("Your pet's code. A friend scans it in Tama and your pets meet for a play date.", "ペットのコード。ともだちがTamaでよみとると、ペットどうしがあそべます。"),
        "scan_code": ("Scan a friend's code", "ともだちのコードをよみとる"),
        "scan_line": ("Point the camera at a friend's pet code.", "ともだちのペットのコードにカメラをむけてね。"),
        "no_camera": ("The camera can't scan codes on this device. Paste their link instead.", "このきかいではよみとれません。リンクをはりつけてね。"),
        "together_line": ("Look after %@ together with a friend: you both see the same pet, and whatever either of you does shows on both phones. No sign-in, it goes through iCloud.", "ともだちと%@をいっしょにそだてよう。おなじペットがふたりのiPhoneに。どちらかのおせわがふたりにとどきます。iCloudをつかうので、ログインはいりません。"),
        "together_start": ("Share %@ with a friend", "%@をともだちとシェア"),
        "together_code": ("Your friend scans this to look after the same pet.", "ともだちがこれをよみとると、おなじペットをそだてられます。"),
        "together_joined": ("You're looking after this pet together.", "いっしょにそだてています。"),
        "together_send": ("Send the invite", "しょうたいをおくる"),
        "together_text": ("Help me look after %@ in Tama!", "Tamaで%@をいっしょにそだてよう！"),
        "together_setup": ("Sharing a pet is switched on once its iCloud space is set up.", "iCloudのじゅんびができたら、ペットのシェアがつかえます。"),
        "synced": ("Up to date", "どうきずみ"), "syncing": ("Syncing…", "どうきちゅう…"),
        "stop_sharing": ("Stop sharing", "シェアをやめる"), "leave_shared": ("Stop looking after it", "いっしょにそだてるのをやめる"),
        "join_title": ("Look after %@ together?", "%@をいっしょにそだてる？"),
        "join_body": ("%@ will live on both phones. %@ waits safely aside and comes back when you stop.", "%@がふたりのiPhoneでくらします。%@はまっていて、やめるともどってきます。"),
        "join_yes": ("Look after together", "いっしょにそだてる"), "cancel": ("Cancel", "キャンセル"),
        "share_failed": ("Couldn't reach iCloud. Try again in a moment.", "iCloudにつながりません。すこししてからもういちど。"),
        "share_off": ("Sharing pets isn't on yet.", "ペットのシェアはまだつかえません。"),
        "share_icloud": ("Sign in to iCloud in Settings to share a pet.", "せっていでiCloudにサインインしてね。"),
        "share_offline": ("Offline. It'll catch up when you're back online.", "オフライン。つながったらどうきします。"),
        "share_ended": ("Your friend stopped sharing. Your own pet is back!", "シェアがおわりました。じぶんのペットがもどってきたよ！"),
        "j.joined": ("Started looking after %@ with a friend", "ともだちと%@をそだてはじめた"),

        // Arcade
        "arcade": ("Arcade", "ゲームセンター"), "tap_start": ("TAP TO START", "タップでスタート"),
        "clear": ("CLEAR!", "クリア！"), "game_over": ("GAME OVER", "ゲームオーバー"), "new_best": ("NEW BEST!", "さいこうきろく！"),
        "close": ("Close", "とじる"),
        "g.guess": ("Left or Right", "みぎ？ひだり？"), "g.guess_line": ("Guess which way your pet hops. 3 of 5 wins.", "どっちにとぶかあててね。5かい中3かいでかち。"),
        "g.catcher": ("Catch", "キャッチ"), "g.catcher_line": ("Catch stars and hearts, dodge skulls. 10 to win.", "ほしとハートをキャッチ、ドクロはよけて。10こでかち。"),
        "g.maze": ("Maze", "めいろ"), "g.maze_line": ("Lead your pet through the dark to the star.", "くらいめいろでほしまでつれていこう。"),
        "g.bounce": ("Bounce", "バウンス"), "g.bounce_line": ("Your pet is the ball. Break every brick.", "ペットがボールに！ブロックをぜんぶこわそう。"),
        "g.match": ("Snack Match", "おやつパズル"), "g.match_line": ("Swipe snacks into rows of 3. 600 in 20 moves.", "おやつを3つならべよう。20手で600点。"),
        "g.hue": ("Hue", "いろならべ"), "g.hue_line": ("Tap two squares to swap them. Put the colours back in order.", "2つタップでいれかえ。いろをじゅんばんにもどそう。"),
        "g.memory": ("Memory", "しんけいすいじゃく"), "g.memory_line": ("Find all 8 pairs in 60 seconds.", "60びょうで8ペアみつけよう。"),
        "g.hop": ("Hop", "ジャンプ"), "g.hop_line": ("Tap to jump the poops and rocks. Hold to jump higher.", "タップでジャンプ。ながおしでたかくとぶ。"),

        "catch_title": ("Catch!", "キャッチ！"),
        "catch_line": ("Catch stars and hearts, dodge the skulls. 8 to win.", "ほしとハートをキャッチ、ドクロはよけてね。8こでかち。"),
        "guess": ("Left or right?", "みぎ？ひだり？"), "score": ("SCORE %d", "スコア %d"), "time": ("TIME %d", "のこり %d"),

        // Minigame
        "game_title": ("Left or right?", "みぎ？ひだり？"),
        "game_line": ("Guess which way %@ will look. 3 of 5 wins.", "%@がどっちをむくかあてよう。5回中3回でかち。"),
        "left": ("Left", "ひだり"), "right": ("Right", "みぎ"),
        "win": ("You win! +%d coins", "かち！ +%dコイン"), "lose": ("So close…", "ざんねん…"),
        "round": ("ROUND %d/5", "%d/5かいめ"), "again": ("Again", "もういちど"), "done": ("Done", "おわり"),
        "too_tired": ("Too tired to play", "つかれてあそべない"),

        // Walk
        "walk_title": ("Walk together", "いっしょにおさんぽ"),
        "walk_today_label": ("steps today, counted by your iPhone", "きょうの歩数（iPhoneがかぞえます）"),
        "walk_how": ("What your steps do", "歩数でもらえるもの"),
        "walk_r1_t": ("Coins", "コイン"),
        "walk_r1_b": ("1 coin for every 100 steps, up to 150 coins a day (2 for every 100 with Tama Plus).", "100歩ごとに1コイン、1日150コインまで（Tama Plusなら2コイン）。"),
        "walk_r1_s": ("%d earned today", "きょう%dコイン"),
        "walk_r2_t": ("A happy, trim pet", "ごきげん＆ダイエット"),
        "walk_r2_b": ("Every 2,000 steps is a walk together: +15 happiness and 1 gram lighter.", "2,000歩ごとにいっしょにおさんぽ：ごきげん+15、たいじゅう-1g。"),
        "walk_r2_s": ("%d walks today", "きょう%dかい"),
        "walk_r3_t": ("The big walk", "ビッグウォーク"),
        "walk_r3_b": ("10,000 steps in a day: +25 health and +20 energy, once a day.", "1日10,000歩：けんこう+25、げんき+20（1日1かい）。"),
        "walk_done": ("Done today!", "きょうはたっせい！"), "walk_left": ("%d steps to go", "あと%d歩"),
        "walk_r4_t": ("Company", "いっしょにいる"),
        "walk_r4_b": ("Each walk counts as time together, so your pet won't get lonely.", "おさんぽはいっしょのじかん。さみしくなりません。"),
        "walk_note": ("Steps start again at midnight. Rewards arrive when you open Tama.", "歩数はまよなかにリセット。ごほうびはTamaをひらいたときにもらえます。"),
        "walk_line": ("Your real steps help %@: every 2,000 steps cheer them up and burn a gram, and 10,000 in a day is a health boost. 100 steps earn a coin.",
                      "あなたの歩数が%@のちからに。2,000歩ごとにごきげん＆1gへる。1日10,000歩でけんこうアップ。100歩で1コイン。"),
        "walk_allow": ("Count my steps", "歩数をかぞえる"),
        "walk_none": ("Step counting is off. Turn on Motion & Fitness for Tama in the Settings app.",
                      "歩数がよみとれません。設定アプリでTamaのモーションとフィットネスをオンにしてね。"),
        "walk_today": ("%d steps today", "きょう %d歩"),
        "walk_next": ("Next treat at %d steps", "つぎのごほうびは%d歩"),

        // Shop
        "shop_title": ("Shop", "おみせ"), "owned": ("Owned: %d", "もってる：%d"), "buy": ("Buy", "かう"),
        "wear": ("Wear", "つける"), "worn": ("Wearing", "つけてる"), "take_off": ("Take off", "はずす"),
        "not_enough": ("Not enough coins", "コインがたりない"), "plus_only": ("Tama Plus", "Tama Plus"),
        "food": ("Food", "たべもの"), "toys": ("Toys", "おもちゃ"), "hats": ("Hats", "ぼうし"),
        "get_coins": ("Get coins", "コインをえる"), "have_it": ("Yours", "もってる"),
        "e_food": ("food", "おなか"), "e_fun": ("fun", "ごきげん"), "e_health": ("health", "けんこう"),
        "shop_line_food": ("Treats from the shop. Meals and snacks on the Feed button are always free.", "おみせのおやつ。ごはんボタンのごはんとおやつはいつでもむりょう。"),
        "shop_line_toy": ("Toys are yours for good: play with them from the Play button.", "おもちゃはずっとつかえる。あそぶボタンからあそぼう。"),
        "shop_line_hat": ("Hats are yours for good. Tap one you own to put it on.", "ぼうしはずっとつかえる。タップでかぶせよう。"),
        "coins_line": ("Earn coins by playing, or get a bag from the App Store. Every pack is a one-off purchase, never a subscription.", "あそんでコインをためよう。App Storeでコインのふくろもかえます。サブスクではなく、1回ずつのおかいものです。"),
        "pack_small": ("Bag of coins", "コインのふくろ"), "pack_medium": ("Chest of coins", "コインのはこ"), "pack_large": ("Mountain of coins", "コインのやま"),
        "pack_line": ("%d coins", "%dコイン"),
        "earn_title": ("Ways to earn coins", "コインのため方"),
        "earn_games": ("Win a game: 10 coins", "ゲームにかつ：10コイン"),
        "earn_walk": ("Walk: 1 coin every 100 steps (150 a day)", "あるく：100歩で1コイン（1日150まで）"),
        "earn_grow": ("Your pet grows up: 25 coins", "せいちょう：25コイン"),
        "earn_friends": ("A friend visits: 15 coins a day", "ともだちがくる：1日15コイン"),
        "earn_daily": ("Open Tama each day: 10 coins", "まいにちひらく：10コイン"),
        "store_down": ("The App Store isn't answering right now. Please try again in a moment.", "App Storeにつながりません。しばらくしてからもういちど。"),
        "store_pending": ("Your purchase is waiting for approval.", "しょうにんまちです。"),
        "plus_kind": ("In-App Purchase", "App内課金"),

        // Album
        "album": ("Album", "アルバム"), "album_empty": ("Pets that have gone to the stars will be remembered here.",
                                                         "おほしさまになったペットがここにのこります。"),
        "collection": ("Collection", "ずかん"), "secret": ("Secret", "ひみつ"),

        // Friends
        "friends": ("Friends", "ともだち"),
        "friends_line": ("Invite a friend: send them your pet's card. When they open it in Tama, your pets meet for a play date and both cheer up.",
                         "ともだちをしょうたい：ペットのカードをおくろう。Tamaでひらくと、ペットどうしがあそんでごきげんに。"),
        "invite": ("Invite a friend", "ともだちをしょうたい"),
        "invite_text": ("Come meet %@, my %@ in Tama! Tap to visit: %@", "Tamaの%@（%@）にあいにきて！タップでおでかけ：%@"),
        "enter_code": ("Paste a friend's card", "ともだちのカードをはりつける"),
        "visit": ("Play date!", "あそびにきた！"), "visit_line": ("%@ came to play with %@", "%@が%@とあそびにきた"),
        "met": ("Friends met", "あったともだち"), "bad_code": ("That card can't be read", "カードがよめません"),

        // Settings
        "settings": ("Settings", "せってい"), "language": ("Language", "ことば"),
        "lang.system": ("Automatic", "じどう"), "lang.en": ("English", "English"), "lang.ja": ("日本語", "日本語"),
        "sounds": ("Sounds", "おと"), "haptics": ("Vibration", "しんどう"), "notifications": ("Calls when it needs you", "よびだしのおしらせ"),
        "tutorial_again": ("How to play", "あそびかた"), "about": ("About", "このアプリについて"),
        "tf_tools": ("TestFlight tools", "TestFlightツール"),
        "speed": ("Game speed", "ゲームのはやさ"),
        "next_egg": ("Next egg", "つぎのたまご"), "random": ("Random", "ランダム"),
        "grow": ("Grow to the next stage", "つぎのステージへ"),
        "make_hungry": ("Make hungry", "おなかをへらす"), "make_dirty": ("Make a mess", "うんちをする"),
        "make_sick": ("Make sick", "びょうきにする"), "make_tantrum": ("Start a tantrum", "わがままにする"),
        "make_sleepy": ("Make sleepy", "ねむくする"), "make_lonely": ("Make lonely", "さみしくする"),
        "give_coins": ("Give 500 coins", "500コインもらう"), "add_steps": ("Add 2,000 steps", "2,000歩たす"),
        "kill": ("Send to the stars", "おほしさまにする"), "fresh": ("Start over (new player)", "さいしょから"),
        "plus_reset": ("Act as a new customer", "あたらしいお客さんとして"),
        "unicorn_chance": ("Unicorn: 1 in %d eggs", "ユニコーン：%dこに1こ"),

        // Plus
        "plus": ("Tama Plus", "Tama Plus"),
        "plus_line": ("One payment, yours for good.", "いちどのおしはらいで、ずっと。"),
        "plus_1": ("500 coins straight away", "すぐに500コイン"),
        "plus_2": ("Double coins from games and walks", "ゲームとおさんぽのコインが2ばい"),
        "plus_3": ("A lucky charm: unicorns 4× more often", "ラッキーチャーム：ユニコーンが4ばいでやすく"),
        "plus_4": ("Supports a small independent game", "ちいさなインディーゲームのおうえんに"),
        "plus_buy": ("Get Tama Plus · %@", "Tama Plusにする · %@"), "plus_have": ("You have Tama Plus", "Tama Plusです"),
        "restore": ("Restore purchases", "購入をふくげん"), "terms": ("Terms", "利用規約"),
        "plus_thanks": ("Thank you!", "ありがとう！"),

        // Tutorial
        "tut1_t": ("Welcome to Tama", "Tamaへようこそ"),
        "tut1_b": ("An egg is waiting for you. Keep it warm and see who hatches. It could be a cat, a rabbit, a dog, a bear, a chick, a fox or a penguin… and people say there's a secret one.",
                   "たまごがまっています。あたためて、だれがうまれるかみてみよう。ねこ、うさぎ、いぬ、くま、ひよこ、きつね、ペンギン…ひみつのなかまもいるらしい。"),
        "tut2_t": ("Look after it", "おせわしよう"),
        "tut2_b": ("Watch the bars. Feed it when it's hungry, play when it's bored, clean up the mess and give medicine when it's sick.",
                   "バーをチェック。おなかがすいたらごはん、たいくつならあそぶ、うんちはおそうじ、びょうきならくすり。"),
        "tut3_t": ("Day and night", "ひるとよる"),
        "tut3_b": ("It sleeps at night: turn off the light. If it throws a tantrum, scold it. Calls you ignore count as care mistakes.",
                   "よるはねむるので、でんきをけそう。わがままをいったらしかろう。よびだしをむしするとおせわミスになるよ。"),
        "tut4_t": ("Grow up together", "いっしょにおおきく"),
        "tut4_b": ("Baby, child, teen, adult and senior: good care keeps it well for longer. Walk with your phone, it loves your steps.",
                   "ベビー、こども、ヤング、おとな、シニア。おせわがいいほどながいき。スマホをもってあるこう、歩数がだいすき。"),
        "tut5_t": ("Friends", "ともだち"),
        "tut5_b": ("Send your pet's card to a friend: when they open it, your pets play together.",
                   "ペットのカードをともだちにおくろう。ひらくとペットどうしがあそぶよ。"),
        "start": ("Start", "はじめる"), "next": ("Next", "つぎへ"), "skip": ("Skip", "スキップ"),

        // Notifications
        "n.hungry": ("%@ is hungry!", "%@がおなかをすかせてるよ！"),
        "n.dirty": ("%@ made a mess", "%@がうんちしたよ"),
        "n.sick": ("%@ doesn't feel well", "%@のぐあいがわるいみたい"),
        "n.bored": ("%@ wants to play", "%@があそびたがってるよ"),
        "n.sleep": ("%@ is sleepy: lights off?", "%@がねむそう。でんきをけしてあげて"),
        "n.hatch": ("Your egg is hatching!", "たまごがかえるよ！"),
        "n.body": ("Tap to look after them", "タップしておせわしよう"),
    ]
}

extension L {
    static let items: [String: (String, String)] = [
        "item.apple": ("Apple", "りんご"), "item.fish": ("Fish", "おさかな"), "item.parfait": ("Parfait", "パフェ"),
        "item.vitamin": ("Vitamins", "ビタミン"), "item.ball": ("Ball", "ボール"), "item.musicbox": ("Music box", "オルゴール"),
        "item.hat_bow": ("Bow", "リボン"), "item.hat_flower": ("Flower", "おはな"), "item.hat_cap": ("Cap", "キャップ"),
        "item.hat_party": ("Party hat", "パーティー"), "item.hat_crown": ("Crown", "おうかん"),
        "item.milk": ("Milk", "ミルク"), "item.cookie": ("Cookie", "クッキー"), "item.strawberry": ("Strawberry", "いちご"),
        "item.candy": ("Candy", "キャンディ"), "item.donut": ("Donut", "ドーナツ"), "item.fries": ("Fries", "ポテト"),
        "item.taiyaki": ("Taiyaki", "たいやき"), "item.icecream": ("Ice cream", "アイス"), "item.cupcake": ("Cupcake", "カップケーキ"),
        "item.sushi": ("Sushi", "おすし"), "item.burger": ("Burger", "ハンバーガー"), "item.pizza": ("Pizza", "ピザ"),
        "item.ramen": ("Ramen", "ラーメン"), "item.yarn": ("Yarn", "けいと"), "item.kite": ("Kite", "たこ"),
        "item.robot": ("Robot", "ロボット"), "item.plush": ("Teddy", "ぬいぐるみ"), "item.hat_beanie": ("Beanie", "ニットぼう"),
        "item.hat_witch": ("Witch hat", "まじょのぼうし"), "item.hat_chef": ("Chef hat", "コックぼう"), "item.hat_tiara": ("Tiara", "ティアラ"),
    ]
}
