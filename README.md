# 火候大師：廚房實戰（Chef's Heat）

Godot 4.3 製作的 2.5D 廚房火候遊戲。介面全繁體中文、大字粗體高對比，支援電腦、Android Fold（展開／折疊）、iPhone 直向／橫向與 iPhone SE。

- 線上試玩：https://allen640107-gh.github.io/chefs-heat-godot/
- 原始碼：https://github.com/allen640107-GH/chefs-heat-godot

## 玩法
5 道料理：完美荷包蛋、香煎厚切牛排（目標五分熟）、滑嫩炒蛋、蒜香炒青菜、香脆炸雞腿。

- **教學模式**：上方步驟提示＋左側鍋溫計與最佳火力安全區。
- **實戰模式**：沒有提示，依熟度、火候控制、外觀色澤評 S／A／B／失敗，並列出明確的失敗原因（沒倒油黏鍋、外焦內生、油溫過低吸油軟爛、太早起鍋未熟、燒焦等）。
- **碎念大廚**：右側常駐大廚，依操作切換 9 種表情並跳出大字氣泡，附情緒分組演出的老師傅配音（毒舌：尖酸不耐煩；溫柔：穩重長輩）。可切換「毒舌大廚／溫柔師父／靜音」。
- **音效**：開火、倒油、打蛋、隨火力與鍋溫變化的煎炒／油炸滋滋聲、翻面、下奶油、翻炒、起鍋、評分音效，以及廚房環境底噪。「音量」控制總音量，「音樂」只控制配樂，「音效」只控制音效與配音，三者互相獨立；網頁版第一次點擊或觸控會自動解鎖音訊。
  - 注意：不要在執行期新增 AudioServer 音軌，Godot 4.3 網頁版會因此整個靜音。改完音訊請跑 `python3 tests/qa_audio_rms.py <網址>`（量實際輸出 RMS 與峰值）。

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
- `assets/voice/`：大廚配音（edge-tts 免費產生；毒舌 zh-CN-YunjianNeural、溫柔 zh-TW-YunJheNeural，經 Praat／ffmpeg 調整）。重配：`pip install -r tools/requirements-voice.txt && python3 tools/make_voice.py`，檢查：`python3 tools/check_voice.py --acting`
- `assets/fonts/NotoSansTC-Bold.otf`：Noto Sans CJK TC Bold（SIL OFL），已子集化
- `tools/`：音效與配音產生腳本
- `tests/`：Playwright 測試腳本

## 環境變數
不需要任何環境變數、API 金鑰或密碼。

## 存檔
設定（大廚風格、音量、靜音、模式）與各料理最佳評分存在 `user://save.json`（瀏覽器為 IndexedDB）。存檔版本 1，讀取時會合併缺少欄位，不會降級或刪除較新的存檔。

## 測試介面
網頁版提供 `window.__ch`（`state()`、`press(id)`、`step(sec)`、`buttons()`），供自動化測試使用。
