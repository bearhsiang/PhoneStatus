# 手機狀態

簡單的 iOS 裝置狀態儀表板，使用 SwiftUI 建置。

## 開啟與執行

1. 用 Xcode 開啟 `PhoneStatus.xcodeproj`。
2. 選擇 `PhoneStatus` scheme 和 iPhone Simulator 或已連接的 iPhone。
3. 按下 Run。

在 Xcode 按 Run 會建置並啟動 app。以下命令只會建置，不會啟動：

```sh
xcodebuild -project PhoneStatus.xcodeproj -scheme PhoneStatus \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

若要從終端機啟動，先在 Xcode 開啟一台 iPhone Simulator，接著執行：

```sh
xcodebuild -project PhoneStatus.xcodeproj -scheme PhoneStatus \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/PhoneStatusDerived \
  CODE_SIGNING_ALLOWED=NO build
xcrun simctl install booted /tmp/PhoneStatusDerived/Build/Products/Debug-iphonesimulator/PhoneStatus.app
xcrun simctl launch booted com.seal.PhoneStatus
```

儀表板每兩秒更新一次電池、可用與總儲存空間、本 app 記憶體用量、低耗電模式、系統熱狀態和開機時間；裝置型號與 iOS 版本也會顯示。網路卡會即時顯示連線介面、低資料／高成本狀態和 IPv4／IPv6／DNS 能力。

儀表板也顯示螢幕最高更新率、原生解析度、縮放比例和亮度；CPU 核心數、實體記憶體、Metal GPU 名稱與資源預算；相機／麥克風、動作感測器、觸覺、NFC 和生物辨識能力；以及常見輔助使用設定狀態。

「Process」頁籤顯示本 app 的 CPU 與記憶體使用量。iOS 不允許一般 app 讀取其他 app process 的效能資料；熱狀態是系統等級指標，不是分區溫度或精確溫度。螢幕更新率顯示硬體上限，不代表系統動態調整時的每一刻實際刷新率。
