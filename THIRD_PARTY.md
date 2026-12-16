# Credits and third-party licenses

Siptime’s [MIT license](LICENSE) covers the original app and plugin. The following components retain their own copyrights and licenses.

| Component | Source and scope | License |
| --- | --- | --- |
| fitbit-air | [Thore Koritzius, revision 94a8e44](https://github.com/ThoreKoritzius/fitbit-air/tree/94a8e4419da359491962822e17ce1001d62a951e/android/core). Siptime includes the Android core sources, tests, consumer rules and native libraries. | [MIT](packages/siptime_air/android/vendor/LICENSE) and the exceptions below |
| Golden Gate | [Google Health API, revision b8a6f25](https://github.com/Google-Health-API/golden-gate/tree/b8a6f2552e12aaf92c1549dc88a41c9b7e73f1aa). Includes adapted Android bindings. | [Apache 2.0](packages/siptime_air/android/vendor/LICENSE-APACHE-2.0) and [notices](packages/siptime_air/android/vendor/third_party/golden-gate/NOTICE) |
| Mbed TLS | [2.28.10](https://github.com/Mbed-TLS/mbedtls/tree/2fc8413bfcb51354c8e679141b17b3f1a5942561), linked into `libgg.so` | [Apache 2.0 option](packages/siptime_air/android/vendor/third_party/mbedtls/LICENSE) |
| lwIP | Golden Gate submodule, linked into `libgg.so` | [BSD 3-Clause](packages/siptime_air/android/vendor/third_party/lwip/COPYING) |
| Manrope | [The Manrope Project Authors](https://github.com/googlefonts/manrope) | [SIL Open Font License 1.1](assets/Manrope-OFL.txt) |

The [upstream notices](packages/siptime_air/android/vendor/THIRD_PARTY_NOTICES.md) identify additional attributions and link to the native build script and Android patch. The [native manifest](packages/siptime_air/android/vendor/native-manifest.json) records the source revisions and SHA-256 digests of the six prebuilt libraries. The upstream example app is excluded.

The plugin ships [license notices](packages/siptime_air/notices.txt) and registers them with Flutter. The app registers Manrope’s license. Flutter also bundles its own dependency notices. Keep the relevant notices with redistributed builds.

[AirBuzz](https://github.com/octavi42/airbuzz-app) is an optional separate iOS app. No AirBuzz code or Google Health app binaries are included. Fitbit and Google are trademarks of their respective owners.
