# F-Droid ビルド

## 2.5.4 の掲載申請

2026-12-12 に [掲載申請 MR !54059](https://gitlab.com/fdroid/fdroiddata/-/merge_requests/54059) を 2.5.4 に更新した。
[ビルド設定](https://gitlab.com/ryuya0124/fdroiddata/-/blob/5872d36f97a55c28cd6fa72adae0449cbc45ebab/metadata/net.ryuya_dev.mnc.yml) は、
[2.5.4 のリリース用ワークフロー](https://github.com/ryuya0124/Rytmica/blob/587e291911776f6945be55c03eddb8600721a2bc/.github/workflows/release_build.yml)
から `FLUTTER_VERSION` を読み取る。このタグの `.fvmrc` に残っている 3.47.8 を使うと公開版を再現できない。

Flutter SDK をタグでチェックアウトすると、3.50.0 の stable チャンネルでは既定で無効な HCPP が有効になり、
`AndroidManifest.xml` に `io.flutter.embedding.android.EnableHcpp` が追加される。
F-Droid ではビルド時に `FLUTTER_ENABLE_HCPP=false` を指定して公開版と同じ条件にそろえる。

[申請元の CI](https://gitlab.com/ryuya0124/fdroiddata/-/pipelines/3189743073) は全 9 項目に成功した。
[再現ビルド](https://gitlab.com/ryuya0124/fdroiddata/-/jobs/18911954391) では ARM32（401）、ARM64（402）、x86_64（403）のすべてが公開 APK と一致し、
[APK 検査](https://gitlab.com/ryuya0124/fdroiddata/-/jobs/18911954399) も通過した。
2026-12-12 時点で F-Droid 本体での 2.5.4 の CI と MR のマージは未確認。

## 過去の検証結果

2.5.2 の [公式 F-Droid CI](https://gitlab.com/fdroid/fdroiddata/-/pipelines/3021713267) は成功した。掲載 MR は未マージ。

2.5.4 は Flutter 3.50.0 と更新済みライブラリでビルドし、ARM32・ARM64・x86_64 の独立した署名なしビルドに公開署名をコピーした結果、配布 APK とバイト単位で一致した。署名、16 KB アラインメント、暗号化依存メタデータブロックがないことも確認済み。
[検証記録](release-validation/android-fdroid-2.5.4.json) と [更新パッチ](https://github.com/ryuya0124/Rytmica/releases/download/2.5.4/fdroid-2.5.4-update.patch) を公開した。

ソースは GitHub で管理し、公式掲載のビルド定義は
[fdroiddata](https://gitlab.com/fdroid/fdroiddata) へ提出する。
Android application ID は `net.ryuya_dev.mnc`。

2026-10-25 に [掲載申請 MR !54059](https://gitlab.com/fdroid/fdroiddata/-/merge_requests/54059)
を作成した。メンテナーが実行した [公式 CI](https://gitlab.com/fdroid/fdroiddata/-/pipelines/2986212718)
ではビルド・ソース検査・lint・schema などが成功し、`check apk` だけが
公開 APK の暗号化された `Dependency metadata` 署名ブロックを検出して失敗した。

2026-11-03 に APK の `dependenciesInfo.includeInApk` を無効化した。
Play 向け AAB の依存関係情報は保持する。既存の 2.5.2 配布ファイルは変更せず、
追加ブロックだけを除去した `Rytmica-FDroid-Clean-Android-<ABI>-2.5.2.apk` を公開した。
ZIP 内の全エントリーと署名ブロックが元 APK と同一で、正規証明書による
`apksigner` 検証と 16 KB アラインメント検証を通過している。
今後のリリーススクリプトもこのファイル名を生成する。
[独立した署名なし Linux ビルド](https://github.com/ryuya0124/Rytmica/actions/runs/41592067405)
も成功し、公開署名を戻した 3 種類の APK は修正版とバイト単位で一致した。
[2.5.2 の検証記録](release-validation/android-fdroid-clean-2.5.2.json) を参照。
更新した申請に対する公式 F-Droid CI と掲載審査は、これとは別に必要。

F-Droid 公式ビルド環境イメージで、ARM32・ARM64・x86_64 のソーススキャンと
ビルドが通過した。各 APK に GitHub CI 成果物の公開署名をコピーし、既存の署名証明書での
検証と SHA-256 の完全一致を確認している。
[検証記録](release-validation/android-2.5.1.json) に環境と各 APK のハッシュを記録した。
JNI ライブラリの一時パスに依存するビルド ID を除去し、アプリのビルドパスと
PUB_CACHE のパスを揃えて再現可能にしている。公式 GitLab CI と掲載審査は別途必要。

## 署名なし APK のビルド

対象リビジョンのリリース用ワークフローで指定された Flutter を使う。2.5.4 は 3.50.0、現在の開発版は 3.50.2 を使う。
JDK 21、Android SDK 37.0、
NDK r28c を用意し、以下で生成する。Android のビルドツールは
AGP 9.2.1 / Gradle 9.4.1 / Kotlin 2.4.21 を使用する。
AGP 9.1.0 は現在配布されている SDK 37.0 をクリーン環境で解決できない。

```sh
export FLUTTER_ENABLE_HCPP=false
flutter pub get --enforce-lockfile
ORG_GRADLE_PROJECT_fdroid=true flutter build apk --release
# 例: 2.5.4 の ARM64 だけの APK（Android versionCode 402）
ORG_GRADLE_PROJECT_fdroid=true flutter build apk --release --split-per-abi --target-platform=android-arm64 -PrytmicaAbi=arm64-v8a
```

`ANDROID_KEYSTORE_PATH` など通常の署名用環境変数は設定しない。
F-Droid モードと署名情報を併用するとビルドは停止する。
このオプションを指定しない通常のリリースでは、本番署名情報が必須となる。

GitHub Actions の `Flutter Android Build` で `distribution: fdroid` と `abi` を指定しても
同じビルドを確認できる。初回の [CI ビルド](https://github.com/ryuya0124/Rytmica/actions/runs/40151821117)
は成功し、パッケージ ID・2.5.1（36）・署名が付いていないことを検証済み。
これは F-Droid 自身のスキャナーやビルド環境での成功を保証するものではない。

日英の紹介文・アイコン・変更履歴は `fastlane/metadata/android/` に置く。
`images/phoneScreenshots/` は Android 17（API 37）のエミュレーターで撮影した
1080×2400px の画像を各言語 5 枚収録している。
初回申請は完全なコミット SHA に固定し、将来の更新はタグと `pubspec.yaml` から取得する。

2.5.1 以降は Android の versionCode を `pubspec のビルド番号 × 10 + ABI 番号` に揃える。
2.5.4 の通常版は 400、ARM32 は 401、ARM64 は 402、x86_64 は 403。
次回の通常版 410 はこれらすべてを更新できる。自動更新側も同じ `VercodeOperation` を使う。
詳細は [Android signing](ANDROID_SIGNING.md) を参照。

申請は [再現ビルド](https://f-droid.org/docs/Reproducible_Builds/) と
ビルドごとの `binary` URL、`AllowedAPKSigningKeys` を使う。
F-Droid が一致を検証できた開発者署名の APK のみを配布する構成とし、
GitHub 版と同じ署名鍵を維持する。本番の秘密鍵・パスワードは fdroiddata に渡さない。

2.5.1 の再現ビルド APK は `Rytmica-FDroid-Android-<ABI>-2.5.1.apk` として
既存の GitHub Release に追加する。通常版と同じ署名・バージョン番号を使い、
JNI のビルド ID だけを再現可能にした専用成果物を区別する。
以後のリリーススクリプトも F-Droid 用のファイル名を生成する。

`Publish GitHub Release` はまずドラフトを作る。ビルド・署名・再現性の検証後に公開する。
