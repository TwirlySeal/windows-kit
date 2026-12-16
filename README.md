# Windows Kit

The goal of this project is to let you call Windows APIs from Swift and make
them as idiomatic as possible. This is accomplished by generating a
*language projection*: bindings that map Windows API concepts to equivalent
Swift ones. These bindings will be distributed as libraries that anyone can use
to develop Windows apps using Swift.

Windows APIs provided by this project will include:

- [Windows SDK](https://learn.microsoft.com/en-us/windows/apps/windows-sdk/)

- [Windows App SDK](https://learn.microsoft.com/en-us/windows/apps/windows-app-sdk/)

- [Windows Driver Kit (WDK)](https://learn.microsoft.com/en-us/windows-hardware/drivers/)

- [Edge WebView2 SDK](https://learn.microsoft.com/en-us/microsoft-edge/webview2/landing/)

- [DirectX 12 (Agility SDK)](https://devblogs.microsoft.com/directx/landing-page/)

- [DirectStorage SDK](https://learn.microsoft.com/en-us/windows/win32/dstorage/dstorage-portal)

See [architecture.md](docs/architecture.md) to learn how Windows Kit works.

## Licence

Windows Kit uses the same licence as
[Swift](https://www.swift.org/legal/license.html): Apache 2.0 with a Runtime
Library Exception. It allows you to use this library in compiled software
without needing to include copyright attribution in your final binary product.
