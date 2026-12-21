<!-- 指南網址：https://steamcommunity.com/sharedfiles/filedetails/?id=3817839726 -->
<!-- Steam 指南稿源（繁中，本體、模組、Loot Quality 三個翻譯包共用，不做英文與簡中）：完整說明以本指南為準，簡介只放摘要。格式與同步方式見 pz-family-docs/release.md「完整說明：Steam 指南」 -->
<!-- 標題：📖 中文翻譯包 Chinese Translation MOD 完整說明：安裝、排序與常見問題 -->
<!-- 摘要：Minidoracat 如一漢化組中文翻譯包（本體完全翻譯、模組翻譯、Loot Quality System 中文翻譯）的說明：該訂哪些、本體翻譯包含什麼、載入順序、多人伺服器設定、已知限制、常見問題與回報方式。 -->
=== 🚀 快速上手
三個翻譯包共用這份說明：

本體完全翻譯：
https://steamcommunity.com/sharedfiles/filedetails/?id=3386633401

模組翻譯：
https://steamcommunity.com/sharedfiles/filedetails/?id=3765907717

Loot Quality System 中文翻譯：
https://steamcommunity.com/sharedfiles/filedetails/?id=3764426437

[olist]
[*] [b]訂閱[/b]：訂閱本體完全翻譯；有裝其他 Workshop 模組，再訂閱模組翻譯。
[*] [b]啟用[/b]：在主選單「模組」（MODS）勾選翻譯包。單人舊存檔有自己的模組清單，要另外開：「載入遊戲」（LOAD）選存檔 →「更多...」（MORE...）→「選擇模組...」（Choose Mods...），勾選並排好順序。
[*] [b]改成中文[/b]：主選單 OPTIONS → USER INTERFACE (UI) → Language，選 Chinese (Traditional) 或 Chinese (Simplified)，再把遊戲完整關掉重開。
[*] [b]排序[/b]：在「模組」→「模組順序」把翻譯包拖到最後，本體翻譯倒數第二、模組翻譯最後（見「載入順序」）。
[*] [b]多人遊戲[/b]：請服主照「多人伺服器設定」把翻譯包加進伺服器。
[/olist]
=== 🧰 該訂哪些？
[table]
[tr][th]翻譯包[/th][th]翻什麼[/th][th]誰要訂[/th][/tr]
[tr][td]本體完全翻譯[/td][td]遊戲本體：介面、物品、地圖、報紙傳單等[/td][td]每個人；只玩原版訂這個就夠了[/td][/tr]
[tr][td]模組翻譯[/td][td]其他 Workshop 模組，支援 1550+ 個（含已下架的）[/td][td]有裝模組的人，和本體完全翻譯一起訂[/td][/tr]
[tr][td]Loot Quality System 中文翻譯[/td][td]Loot Quality System 的品質階級、物品提示、沙盒選項[/td][td]有裝 Loot Quality System 的人[/td][/tr]
[/table]
[list]
[*] [b]有沒有支援你的模組[/b]：查[url=https://github.com/Minidoracat/MinidoracatModLangFor42/blob/main/SUPPORTED_MODS.md]完整支援 MOD 清單[/url]。
[*] [b]簡體中文玩家[/b]：一定要裝本體完全翻譯。原版字型少了近千個簡體字，只裝模組翻譯會缺字、像亂碼。
[/list]
=== 🧰 本體完全翻譯包含什麼？
[list]
[*] [b]地圖[/b]：出生點、城市名稱、地圖標籤、地圖圖片、地圖選項面板；街道名稱單人、多人都是中文。
[*] [b]報紙與書籍[/b]：報紙、傳單的內容與圖片（繁中、簡中各一套），技能書書名，新手引導。
[*] [b]英文殘留修復[/b]：護照、身分證等動態命名物品；釣魚視窗、管理面板、除錯選單等介面。
[*] [b]中文換行[/b]：不需空格也能正確斷行。
[/list]
=== 🧰 載入順序
同一句文字有好幾份翻譯時，通常是[b]排在後面的生效[/b]。翻譯包要排在所有模組後面，預設順序：
[code]… 其他模組 … ; 本體完全翻譯 ; 模組翻譯[/code]
[list]
[*] [b]會改寫原版文字的模組[/b]：例如 Detailed Descriptions for Occupations and Traits、Moodle Descriptions Expanded、Named Skill VHS Tapes。模組翻譯只在那個模組啟用時顯示它改寫的中文版本，沒裝的模組不會改到原版文字。
[*] [b]模組自己附中文的改寫[/b]：模組翻譯沒收錄的地方，想看模組自帶的中文，就把那個模組排在本體完全翻譯後面。
[*] [b]單一模組的翻譯[/b]（例如 Loot Quality System 中文翻譯）：排在它的主模組之後、這兩個翻譯包之前。
[*] [b]想用別人翻的版本[/b]：那個模組在支援清單裡、你想看另一份譯文，就把那份排在模組翻譯後面。模組改寫的原版文字例外，模組翻譯會看你開了哪些模組另外套用，排序不一定換得掉。
[*] [b]「自動」按鈕[/b]：會重排所有模組。按過之後，請確認翻譯包還在最後，不在就手動拖回去。
[/list]
[h3]不想讓模組改寫原版文字[/h3]
把本體完全翻譯拖到最後一個：
[code]… 其他模組 … ; 模組翻譯 ; 本體完全翻譯[/code]
原版文字就一律顯示本體完全翻譯的譯法，模組改寫的版本不套用；遊戲內「MOD 文字衝突」清單會註明這件事。
=== ⚙️ 多人伺服器設定
多人遊戲載入的是[b]伺服器指定的模組清單[/b]。翻譯包要由服主加進伺服器才會生效，玩家自己訂閱、勾選不會帶進去。
[table]
[tr][th]翻譯包[/th][th]創意工坊 ID[/th][th]Mod ID[/th][/tr]
[tr][td]本體完全翻譯[/td][td]3386633401[/td][td]CatLangFor42[/td][/tr]
[tr][td]模組翻譯[/td][td]3765907717[/td][td]CatModLangFor42[/td][/tr]
[tr][td]Loot Quality System 中文翻譯（主 MOD 也要加）[/td][td]3764426437[/td][td]MinidoracatLootQualityLangFor42[/td][/tr]
[/table]
[h3]服主設定[/h3]
[list]
[*] [b]遊戲內開伺服器[/b]：在伺服器設定裡，把翻譯包加進「伺服器使用的創意工坊物品」（創意工坊 ID）與「伺服器使用的模組」（Mod ID）兩個清單。
[*] [b]專用伺服器[/b]：設定檔 ini 的 [b]WorkshopItems=[/b] 加創意工坊 ID、[b]Mods=[/b] 加 Mod ID，兩處都要加。少了 WorkshopItems= 伺服器不會下載。
[*] [b]Mods= 的尾端[/b]：寫成 [b]\CatLangFor42;\CatModLangFor42[/b]，之後新增的模組一律插在這兩項前面。不想讓模組改寫原版文字，尾端改成 [b]\CatModLangFor42;\CatLangFor42[/b]。
[*] [b]玩家連線[/b]：遊戲會提示下載伺服器需要的創意工坊物品。
[/list]
=== ⚠️ 已知限制
[h3]單人都是中文，進伺服器卻有些字是英文？[/h3]
有些文字是[b]伺服器先用自己的語言組好、再送給玩家[/b]的：電視與電台節目、天氣廣播、刮刮樂刮開後的名稱、鑰匙圈、在伺服器上屠宰取得的肉品名稱等。伺服器跑英文環境時，送來的就是英文。
[list]
[*] [b]大部分會還原[/b]：本體完全翻譯會在玩家這一端還原成中文。伺服器和自己的翻譯包都要是最新版。
[*] [b]電視、電台與天氣廣播[/b]：字幕與聊天視窗依每位玩家自己的遊戲語言顯示，同一台伺服器上的英文玩家照樣看到英文。
[*] [b]仍改不到的[/b]：例如技能升級時頭頂跳出的「學會配方」提示。Loot Quality System 加上品質的物品，也可能留著當時的英文名稱。
[/list]
[h3]服主要讓伺服器用中文組字[/h3]
[list]
[*] [b]怎麼設[/b]：在啟動參數加上 [b]-Duser.language=CH[/b]，同時把伺服器帳號的 Zomboid/options.ini 設成 [b]language=CH[/b]（只加參數，可能被 options.ini 蓋回去）。
[*] [b]代價[/b]：由伺服器組字的文字會全伺服器統一成中文，英文玩家也會收到中文；電視、電台與天氣廣播不受影響，照樣各自語言。
[/list]
=== ❓ 常見問題
[h3]裝好了還是英文？[/h3]
[list]
[*] 照「快速上手」檢查：翻譯包都勾選了、排在最後、遊戲語言是中文；多人要服主加進伺服器。
[*] 有些名稱在遊戲啟動時就決定了，切換語言或更新翻譯包後要完整重啟遊戲。
[/list]
[h3]只有某個模組還是英文？[/h3]
[list]
[*] 支援清單上沒有（連結在「該訂哪些？」）：可以許願，見「回報方式」。
[*] 清單上有：模組剛更新的文字會陸續補上；寫死在模組程式裡的（清單「涵蓋範圍」欄有 ⚠️），單靠翻譯檔改不了。
[/list]
[h3]要不要跟「統一中文漢化」「統一模組漢化」一起訂？[/h3]
[list]
[*] 不必：兩邊是合作關係，本體完全翻譯本身就有完整的繁簡中文，模組翻譯是如一漢化組授權的繁中版，也含簡中。
[*] 都開也不會互相破壞，把我們的翻譯包排在它們後面即可。
[/list]
[h3]訂閱了，模組清單卻找不到？[/h3]
[list]
[*] 清單裡的名稱跟 Workshop 標題不一樣：本體完全翻譯叫「[B42]Chinese translation For 42 by Minidoracat 如一漢化組」。
[*] 在搜尋框輸入 Mod ID（CatLangFor42／CatModLangFor42）或創意工坊 ID 直接找。
[/list]
[h3]有看到但不能勾選？舊版遊戲能用嗎？[/h3]
[list]
[*] 不能勾選，是遊戲版本太舊，或少裝了必要的 MOD：請把遊戲更新到最新版；Loot Quality System 中文翻譯還要先裝 Loot Quality System。
[*] 要留在舊版遊戲：Workshop 只提供最新版，舊檔請到 GitHub 下載對應遊戲版本的檔案（翻譯在裡面的 MOD 資料夾）：[url=https://github.com/Minidoracat/MinidoracatLangFor42/tags]本體翻譯[/url]（最早到 42.17）、[url=https://github.com/Minidoracat/MinidoracatModLangFor42/tags]模組翻譯[/url]。
[/list]
[h3]伺服器設定的「新增已安裝的物品到伺服器清單」找不到？[/h3]
[list]
[*] 改用下面的「透過創意工坊 ID 新增物品到伺服器清單」，直接輸入「多人伺服器設定」列出的創意工坊 ID。
[/list]
=== 💬 回報方式
[list]
[*] [b]遊戲本體的文字[/b]：[url=https://github.com/Minidoracat/MinidoracatLangFor42/issues]本體翻譯 GitHub Issues[/url]。
[*] [b]其他模組的文字、許願新模組[/b]：[url=https://steamcommunity.com/workshop/filedetails/discussion/3765907717/586187095760095861/]支援清單＆翻譯許願／錯誤回報[/url]，那篇有許願與回報格式。
[*] [b]回報時請附上[/b]：截圖、啟用的模組清單、遊戲語言（繁／簡）、單人還是多人。
[*] [b]分不出是本體還是模組的文字[/b]：附上模組清單，我們來判斷。
[*] [b]留言區不好追蹤[/b]：請盡量用 GitHub Issues 或上面的回報串；即時討論到 [url=https://discord.gg/Gur2V67]Discord 社群[/url]。
[/list]
