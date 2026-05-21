# FPGA 實作課期中 Lab：十點半遊戲 🃏

- 作者：4112064201 電資三 鍾冠泓
- 同步發佈於 [GitHub](https://github.com/chungkuanhung/fpga_lab_midterm)

這是一個基於 Xilinx Artix-7 (EGO1 開發板) 的撲克牌遊戲「十點半」硬體邏輯設計。透過 Verilog 撰寫狀態機 (FSM) 來控制發牌、玩家與莊家的要牌邏輯、點數計算，以及七段顯示器與 LED 的視覺回饋。

本專案完全符合嚴格的 Testbench 時序驗證，並針對 EGO1 開發板的硬體特性（如共陰極七段顯示器、按鍵防彈跳）進行最佳化。

## ✨ 核心特色 (Features)

* **純整數運算架構 (No Floating-point)**：為了解決硬體中難以處理小數點 (0.5 點) 的問題，底層邏輯將所有卡牌點數「乘以 2」。例如：0.5 點視為 1，10 點視為 20。爆牌基準線從 10.5 變為 21，完美實現無損精度加法。
* **防死結狀態機 (Anti-Deadlock FSM)**：具備「預判爆牌」的極速反應機制。在抽牌的當下瞬間即提前計算下一步總分，避免在嚴苛的 Testbench 模擬中因時序跟不上而產生 Deadlock。
* **三段式狀態機 (3-Block FSM)**：採用標準的 `Sequential-Combinational-Sequential` 三段式架構。將「狀態轉移」、「次態邏輯」與「資料路徑 (發牌動作)」分離，大幅提升程式碼的可讀性與穩定性。
* **雙遊戲模式 (Dual Modes)**：
    *  **Simple Mode (預設)**：J、Q、K 皆視為 0.5 點。
    * **Hard Mode (困難模式)**：切換開關後，J 與 Q 視為 10 點，K 維持 0.5 點，大幅增加爆牌風險。
* **硬體級視覺呈現**：
    * 精準實作 Active High (共陰極) 七段顯示器編碼。
    * 支援特殊字元：精確繪製 `J`、`Q`、`K` 等英文字母。
    * 半點獨立顯示：點數包含 0.5 時，獨立一格顯示小數點 `.`；整數則顯示上橫線 `-`。

## 🎮 遊戲規則與操作 (How to Play)

遊戲共進行 4 個回合 (Rounds)，每回合由玩家 (Player) 與莊家 (Dealer) 輪流抽牌比大小，目標是讓手牌總和盡量接近 10.5 點且不爆牌。任一方每次最多只能拿 5 張牌。

### 🔘 硬體介面映射 (I/O Mapping)

* **`btn_m` (S2 按鍵)**：開始遊戲 / 玩家要牌 (Hit)。
* **`btn_r` (S0 按鍵)**：玩家停牌 (Stand) / 結算後進入下一回合。
* **`switch` (SW7-P5 開關)**：切換遊戲模式 (0 = Simple 簡單模式, 1 = Hard 困難模式)。
* **`led_mode` (LD2_7 綠燈)**：亮起代表目前處於 Hard Mode (此模式下 J、Q 視為 10 點，K 為 0.5 點)。

### 💡 視覺指示 (Visual Feedback)

* **七段顯示器 (左側 3 格)**：顯示目前動作方的總分數 (包含十位數、個位數、半點符號)。
* **七段顯示器 (右側 5 格)**：顯示目前動作方的手牌內容 (由右至左排列)。
* **結算畫面 (Compare State)**：左側 3 格顯示「莊家總分」，右側 3 格顯示「玩家總分」。
* **勝負燈號 (LED)**：
    * `led[0]` (LD1_0)：綠燈，代表玩家獲勝 (Player Wins)。
    * `led[1]` (LD1_1)：綠燈，代表莊家獲勝 (Dealer Wins)。
    * `led[2]` (LD1_2)：綠燈，代表完成 4 回合，遊戲結束 (Game Done)。

## 📂 檔案結構 (File Structure)

* `tenthirty.v`：主控模組 (Top Module)，包含 FSM、點數計算、按鈕防彈跳與七段顯示器多工掃描控制。
* `lab_mid_LUT.v`：查表模組 (Read-Only Memory)，扮演發牌員角色，內含 52 張洗好順序的撲克牌數值。
* `lab_mid_tenthirty_tb.v`：測試平台 (Testbench)，包含完整 4 回合的邊界測試 (Border Test) 與功能測試 (Functional Test)。
* `lab_midterm.xdc`：硬體約束檔，定義 EGO1 開發板的實體腳位對應。

## 🚀 模擬與燒錄指南 (Simulation & Implementation)

### 1. 執行 Testbench 模擬 (Behavioral Simulation)

因 Testbench 內部包含完整的暖機週期 (Warm-up cycles)，執行時間會超過 Vivado 預設的 1000ns。請依循以下步驟確保模擬完整執行：

1. 將 `tenthirty.v` 的除頻器調整為 `counter[2]` 與 `counter[4]`，避免模擬時間過長。
2. 在 Vivado 中點擊左側 `Run Simulation` -> `Run Behavioral Simulation`。
3. 畫面開啟後，點擊波形圖上的 `Run All`，或在下方 `Tcl Console` 標籤頁輸入指令 `run all` 並按下 Enter。
4. 等待 Console 印出 `[PASS]` 訊息與分數日誌，再點擊波形圖上的 `Zoom Fit` 觀看完整時序。

### 2. 生成位元流與上板 (Generate Bitstream)

本程式碼已經將除頻器 (`counter[15]` 與 `counter[20]`) 調整為適合實體 FPGA 硬體的頻率，保證七段顯示器不會閃爍，且按鈕不會發生多次誤觸。

1. 點擊 `Run Synthesis` -> `Run Implementation` -> `Generate Bitstream`。
2. 開啟 `Hardware Manager`，連接 EGO1 開發板。
3. 將產生的 `.bit` 檔案燒錄至板子中即可開始遊玩。