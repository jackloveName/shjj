# 拾花借记

## 运行

```bash
flutter pub get
flutter run
```

运行静态检查和组件测试：

```bash
flutter analyze
flutter test
```

Web 预览：

```bash
flutter run -d chrome
```

若运行环境无法访问 Flutter 默认 CDN，可构建完全本地的 Web 产物：

```bash
flutter build web --release --no-web-resources-cdn
```

