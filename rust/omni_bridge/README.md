# omni_bridge

C ABI wrapper around the shared `omni_core` crate so Flutter Android can call
the same `dispatch(db, method, args)` used by Desktop (Tauri) and Web.

## Dependencies

- `omni_core` lives in the desktop repo at
  `src-tauri/omni_core` (relative path in `Cargo.toml` assumes both repos sit
  side by side under the same projects folder).
- Build needs Android Rust targets and the NDK, for example:

```bash
rustup target add aarch64-linux-android x86_64-linux-android
cargo install cargo-ndk
cargo ndk -t arm64-v8a -t x86_64 -o android/app/src/main/jniLibs build --release
```

The resulting `libomni_bridge.so` files must be placed in
`android/app/src/main/jniLibs/<abi>/`. The Dart side
(`lib/core/bridge/omni_core_bridge.dart`) loads the library when present and
reports `available = false` when it is missing, so the app still runs without
the native build.
