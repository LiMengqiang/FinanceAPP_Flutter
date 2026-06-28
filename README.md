# FinanceAPP_Flutter

Flutter 实现的期货期权行情 App 学习 Demo，用于验证跨端 UI、状态管理和金融行情页面在 Flutter 技术栈下的实现方式。

## 功能

- 行情页：展示期货连续合约行情，支持刷新最新价、涨跌、涨跌幅、成交量、结算价等字段。
- 自选页：支持合约添加、移除和本地持久化。
- 我的页：展示数据源说明、交易所公开数据入口和风险提示。
- 跨端工程：同一套 Dart 页面逻辑可运行在 iOS 和 Android 工程中。

## 技术栈

- Flutter
- Dart
- Material 3
- shared_preferences
- HttpClient

## 运行方式

```bash
flutter pub get
flutter run
```

## 学习重点

- Flutter 页面布局、组件拆分和状态更新。
- 行情列表、自选列表和本地存储。
- Dart 网络请求与金融行情数据解析。
- 与 React Native、原生 iOS、Harmony 实现进行对比。

## 说明

本项目仅用于移动端技术学习和 Demo 展示，行情数据来自公开网络数据源，不保证实时性、完整性和可用性，不构成任何投资建议。
