# 火候大師：廚房實戰（Chef's Heat）

Godot 4.3 製作的 2.5D 廚房火候遊戲。介面全繁體中文、大字粗體高對比，支援電腦、Android Fold（展開／折疊）、iPhone 直向／橫向與 iPhone SE。

- 線上試玩：https://allen640107-gh.github.io/chefs-heat-godot/
- 原始碼：https://github.com/allen640107-GH/chefs-heat-godot

## v2.0 街機完整版
11 道料理（10 道主線＋1 道隱藏），分 3 章：

| 章節 | 料理 |
|---|---|
| 第 1 章 熱身（節奏放寬） | 完美荷包蛋、滑嫩炒蛋、蒜香炒青菜 |
| 第 2 章 實戰 | 香煎厚切牛排、香煎脆皮鮭魚排、黃金冰花鍋貼、蒜蓉奶油大蝦 |
| 第 3 章 巔峰（火候窗較窄） | 香脆炸雞腿、照燒雞腿排、台式三杯雞 |
| ★ 隱藏 | 主廚秘製脆皮豬五花（累積 20★ 或主線 10 道全通關解鎖） |

- **三種模式**：教學（步驟提示）、實戰（無提示）、限時挑戰（倒數、剩餘時間與連擊加分、記錄最快時間與最高分）。
- **星級**：S=3★、A=2★、B=1★；舊版獎章自動換算星數，舊存檔不會遺失。
- **鍋具**：經典鑄鐵鍋（0★）、台灣傳統黑鐵鍋（6★）、職人不鏽鋼鍋（12★）、法式手工紅銅鍋（18★）、傳說黃金神鍋（24★ 或主線全通）。
- **養鍋**：黑鐵鍋依裝備時完成的道數進化：銀灰新鐵鍋 → 3 道 開鍋燒藍鐵鍋 → 8 道 十年老師傅油亮包漿鎮店神鍋。（炸雞腿用的是深油鍋，外觀不隨鍋具改變，但仍計入養鍋道數。）
- **通關結局**：10 道主線全通後自動播放 4 幕動畫，可略過；主選單「通關回顧」可重看。
- **雙語**：右上角 繁中／EN 一鍵切換並記住。
- **碎念大廚**：毒舌大廚（預設）／溫柔師父／靜音；同一角色固定同一把聲線，情緒只靠語速、停頓與小幅音高變化。
- **音效**：「音量」控制總音量，「音樂」只控制配樂，「音效」只控制音效與配音。網頁版第一次點擊會解鎖音訊。
  - 注意：不要在執行期新增 AudioServer 音軌（Godot 4.3 網頁版會整個靜音）。

### 真實火候規則
- 沒開火不會升溫；關火後鍋子會慢慢降回室溫。
- 冷鍋或沒倒油就下蛋會黏鍋。
- 表層上色／焦度與內部中心熟度分開計算：火太大或油溫過高會外焦內生；油溫太低，炸雞腿會吸油軟爛。
- 牛排兩面分開計熟，翻面有拋起動畫；奶油下鍋會慢慢融化；炸雞腿入油後會冒連續氣泡，氣泡隨油溫變化。

## 操作
- 底部按鈕：各料理的動作（倒油、打蛋、翻面、下奶油、翻炒、爆香蒜頭、下青菜、下油鍋、翻動雞腿、起鍋／撈起瀝油）。
- 火力：關火、小火、中小火、中火、大火。
- 滑鼠點擊或手機觸控皆可。

## 街機介面
- 自訂網頁讀取畫面：主視覺插畫＋金色招牌＋燃燒載入條（\`web/custom_shell.html\`，匯出時自動套用）。
- 主選單：橫向／Fold 展開為「左側主視覺＋右側斜切選關條」，直向為「主廚標頭＋滿版美食橫幅」。橫向版第一下選料理、第二下（或「開火上場」）開始；直向版點一下即選取並顯示「開火」。
- 實戰底部：圓形街機動作鍵＋瓦斯爐五段火力盤。

重做街機素材與讀取畫面（需 Python：Pillow、numpy、scipy，以及 ffmpeg）：
\`\`\`bash
python3 tools/make_arcade_assets.py
python3 tools/make_shell.py
python3 tools/subset_font.py
\`\`\`
插畫原稿在 \`tools/art_src/\`（AI 生成）。

## 怎麼跑（編輯）
1. 安裝 Godot 4.3 stable。
2. 用 Godot 開啟本資料夾的 `project.godot`，按 F5 執行（主場景 `scenes/main.tscn`）。

## 匯出網頁版
```bash
godot --headless --path . --export-release Web docs/index.html
```
- 使用 Compatibility（WebGL2）渲染與單執行緒匯出（`variant/thread_support=false`），不需要 SharedArrayBuffer，可直接放在 GitHub Pages。
- `docs/` 即網頁版，GitHub Pages 由 `main` 分支的 `/docs` 提供。

## 專案結構
- `project.godot`、`export_presets.cfg`
- `scenes/main.tscn`：主場景
- `scripts/main.gd`：全部遊戲邏輯、模擬、畫面、音訊與響應式排版
- `scripts/lines.gd`：大廚台詞
- `assets/img/`：背景、鍋具、大廚表情、各料理階段圖、成品擺盤圖
- `assets/audio/`：料理音效與環境音（程式合成）
- `assets/voice/`：大廚配音（edge-tts 免費產生；毒舌 zh-CN-YunjianNeural、溫柔 zh-TW-YunJheNeural，不做後製移調）。重配：`pip install -r tools/requirements-voice.txt && python3 tools/make_voice.py`，檢查：`python3 tools/check_voice.py --acting`
- `scripts/dishes_new.gd`、`progress.gd`、`menu.gd`、`finale.gd`：新料理引擎、星級與鍋具、選單、結局
- `scripts/i18n.gd`：雙語表，由 `python3 tools/make_i18n.py` 產生（改介面文字後需重跑，再跑 `tools/subset_font.py`）
- `assets/fonts/NotoSansTC-Bold.otf`：Noto Sans CJK TC Bold（SIL OFL），已子集化
- `tools/`：音效與配音產生腳本
- `tests/`：Playwright 測試腳本

## 環境變數
不需要任何環境變數、API 金鑰或密碼。

## 存檔
存在 `user://save.json`（瀏覽器為 IndexedDB）：大廚風格、音量、語言、模式、各料理各模式最佳評級、限時紀錄、裝備中的鍋具、養鍋道數、結局是否看過。讀取時合併缺少欄位，不降級、不刪除舊成績。

## 測試
先匯出並起本機伺服器：`python3 -m http.server 8765 -d docs`
- `tests/qa_tutorial.py <URL>/index.html`：11 道教學全 S
- `tests/qa_routes.py <URL>/index.html <輸出>`：11 道各種結局路線
- `tests/qa_v2.py <URL>/index.html <輸出> [logic|desk,fhd,fold,cover,se,iphone]`：解鎖、鍋具、養鍋、限時、結局與多尺寸截圖
- `tests/qa_buttons.py <URL>/index.html <輸出>`：11 道料理中英按鈕銘牌不重疊、不超框
- `tests/qa_migrate.py <URL>/`：舊存檔遷移
- `tests/qa_audio_rms.py <URL>/`：實際輸出音量與峰值

網頁版提供 `window.__ch`（`state()`、`press(id)`、`step(sec)`、`buttons()`、`qa(obj)`、`finale(t)`、`ta(sec)`）供自動化測試使用。

## 公告欄（notices.json）
公告內容放在 `assets/notices.json`，格式：
```json
{
  "version": "2026.12.28-1",
  "notices": [
    {
      "id": "2026.12.28-1",
      "date": "2026-12-28",
      "category": "update",
      "zh": {"title": "v2.1 更新", "lines": ["..."]},
      "en": {"title": "v2.1 Update", "lines": ["..."]}
    }
  ]
}
```
- `category` 為 `update`（顯示在「更新內容」分頁）或 `notice`（顯示在「公告」分頁）。
- 每次更新：新增一則 `category: "update"` 的公告，`id` 不可重複；把最上面的 `version` 改成新的值（例如日期加序號）。玩家上次關閉時記錄的版本與 `version` 不同，公告欄就會自動跳出；關閉後同一版本不再自動跳出，可從選單「公告」再打開。
- 中英文都要填，英文模式不可出現中文。

## 發佈流程
1. 更新 `assets/notices.json`（新版本號＋新公告）。
2. `python3 tools/make_i18n.py`（若改了文字），重新匯出：
   ```bash
   godot --headless --path . --export-release Web docs/index.html
   cp docs/index.pck /tmp/full.pck
   python3 tools/split_pack.py /tmp/full.pck docs/index.pck docs/extra.pck
   ```
   `split_pack.py` 把其他料理、結局圖與英文配音拆到 `extra.pck`，選單與第一道菜先載入，其餘背景載入、失敗自動重試。
3. `python3 tools/release_check.py`：確認公告版本比上次發佈（`tools/released_notice.json`）新、每則公告都有唯一 id、日期、分類與中英文標題和內容，且 `docs/extra.pck` 存在。
4. 提交並推送 `main`，等 GitHub Pages 更新。
5. 發佈成功後把 `tools/released_notice.json` 的 `released_version` 改成這次的公告版本並提交。

## 加到手機主畫面（PWA）
`docs/manifest.webmanifest`、`docs/sw.js`、`docs/icon-192.png`、`docs/icon-512.png`。Service worker 採「先向網路拿最新版，離線才用快取」，網址固定為 `index.html`，更新後重新開啟即取得新版，公告欄也會照常自動跳出。

## 直式讀取畫面（2026-12-28）

- 直式螢幕的讀取畫面把標題「火候大師／廚房實戰」移到上方原本空著的深色區域，廚師往下移並依畫面高度縮放，帽子、臉與身體完整顯示，不會被標題或進度條遮住。兩側以模糊背景補滿。
- 英文模式的讀取畫面改用英文標誌 MASTER OF HEAT／KITCHEN BATTLE，進度文字（Heating up…／Prepping…／Almost ready…／Serving!）與載入失敗訊息也依上次選擇的語言顯示。英文標誌由 `tools/make_logo_en.py` 產生，原始圖在 `web/loading/`。
- 橫式讀取畫面的版面不變。
