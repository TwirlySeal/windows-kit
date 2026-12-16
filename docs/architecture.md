# Architecture

## Windows APIs

To be able to call Windows APIs from Swift, we need to speak their **ABI**
(Application Binary Interface) which defines how compiled programs can talk to
each other. There are 3 main ABIs used on Windows:

1. The **C** programming language ABI, used by classic Win32 APIs and newer APIs
   that need low level control like
   [IORing](https://learn.microsoft.com/en-us/windows/win32/api/ioringapi/)
   (detailed
   [here](https://windows-internals.com/i-o-rings-when-one-i-o-operation-is-not-enough/)).

2. **COM** (Component Object Model), which adds object-oriented constructs and
   reference counting on top of the C ABI. When COM was introduced, Microsoft’s
   MSVC compiler for C++ lacked ABI stability, meaning binaries compiled with
   one version could not call those compiled with another. Other C++ compilers
   with their own incompatible ABIs were also commonly used in Windows
   development (e.g. Borland, Watcom). COM was designed to be a stable subset of
   the C++ ABI that is uniform across compilers and representable in C (enabling
   interoperability with other languages like Delphi and Visual Basic). COM is
   used by Win32 APIs like DirectX and the Windows Shell API.

3. **WinRT** (Windows Runtime), which is based on COM but adds additional
   metadata to enable automatic generation of bindings for any programming
   language. WinRT is used by modern, high-level Windows APIs for tasks such as
   notifications and UI.

Metadata for Windows APIs is stored in Windows Metadata (WinMD) files. Learn
more about the format [here](windows-metadata.md).

Microsoft’s [win32metadata](https://github.com/microsoft/win32metadata) project
uses the same WinMD format as WinRT to provide projection metadata for Win32
APIs (C and COM). This metadata is generated from Clang-based scraping of
original C/C++ headers augmented with manual curation and annotations to provide
the information needed by modern language projections (such as strong typing,
namespace partitioning, and ownership semantics).

## Data Inputs

Microsoft uses NuGet to distribute Windows Metadata packages:

- Windows SDK (Win32):
  [Microsoft.Windows.SDK.Win32Metadata](https://www.nuget.org/packages/Microsoft.Windows.SDK.Win32Metadata)
  - Includes metadata for the Windows SDK baseline version of DirectX 12

- Windows Driver Kit (Win32):
  [Microsoft.Windows.WDK.Win32Metadata](https://www.nuget.org/packages/Microsoft.Windows.WDK.Win32Metadata)

- Windows SDK (WinRT):
  [Microsoft.Windows.SDK.Contracts](https://www.nuget.org/packages/Microsoft.Windows.SDK.Contracts)

And SDK packages, some of which have metadata:

- Windows SDK (WinRT, COM, and C):
  [Microsoft.Windows.SDK.CPP](https://www.nuget.org/packages/Microsoft.Windows.SDK.CPP)
  - Includes the WinRT metadata from `Microsoft.Windows.SDK.Contracts`
  - Architecture-specific packages (e.g., `Microsoft.Windows.SDK.CPP.x64`,
    `Microsoft.Windows.SDK.CPP.arm64`) provide the `.lib` import libraries

- Windows App SDK (WinRT):
  [Microsoft.WindowsAppSDK](https://www.nuget.org/packages/Microsoft.WindowsAppSDK)
  - Meta-package for the smaller packages that the Windows App SDK is split into
  - Includes WinRT metadata
  - Includes `.lib` import libraries and DLLs for the bootstrapper and runtime
  - Also includes some C and COM APIs without metadata

- Windows Driver Kit (Win32):
  [Microsoft.Windows.WDK.x64](https://www.nuget.org/packages/Microsoft.Windows.WDK.x64)
  /
  [Microsoft.Windows.WDK.ARM64](https://www.nuget.org/packages/Microsoft.Windows.WDK.ARM64)
  - Provides `.lib` import libraries

- Edge WebView2 SDK (WinRT, COM, and C):
  [Microsoft.Web.WebView2](https://www.nuget.org/packages/Microsoft.Web.WebView2)
  - WinRT metadata is included while C and COM APIs do not have metadata
  - Includes `.lib` import libraries and `WebView2Loader.dll`

- DirectX 12 Agility SDK (COM):
  [Microsoft.Direct3D.D3D12](https://www.nuget.org/packages/Microsoft.Direct3D.D3D12)
  - Includes Win32 metadata and runtime DLLs
  - Import libraries are not included because the standard Windows SDK import
    libraries are used instead. New features added in the Agility SDK are
    exposed through COM interfaces and new structures/enums in the updated
    headers, which are resolved at runtime instead of being new DLL exports.
  - Also includes some C APIs

- DirectStorage SDK (COM):
  [Microsoft.Direct3D.DirectStorage](https://www.nuget.org/packages/Microsoft.Direct3D.DirectStorage)
  - Includes Win32 metadata, `.lib` import libraries, and runtime DLLs
  - Also includes some C APIs

To handle APIs that do not have metadata, the plan is to parse
[MIDL](https://learn.microsoft.com/en-us/windows/win32/midl/midl-start-page)
`.idl` files for COM and the original headers for C APIs.

## Implementation

The projection generator is implemented in pure Swift and can be run on Windows,
macOS, and Linux.

## Downloading NuGet packages

The first stage of the pipeline is to resolve dependencies for the NuGet
packages and download them. This is accomplished using a client for the NuGet
Server API written in Swift so that Windows Kit contributors do not need NuGet
or the `dotnet` CLI installed. It is implemented in the `NuGet` target.

## Zip extraction

NuGet packages are served in `.nupkg` format (which is just a renamed `.zip`
file). To extract these packages, the `Zip` target implements:

- A ZIP format parser with Swift Binary Parsing
- A Deflate decompressor, because files within the ZIP archives are compressed
  using Deflate. It uses a `BitSpan` non-copyable LSB bit reader (inspired by
  `ParserSpan` from Swift Binary Parsing) and a two-level lookup table for
  Huffman decoding like `zlib`.

> The ZIP parser, Deflate decompressor, and `BitSpan` could be good to make
> available as standalone libraries

Extracted files from the NuGet packages are cached in a `.winmd-cache` folder
within the working directory.

## Parsing Windows Metadata

A parser for the WinMD format has been implemented in the `WinMD` target using
[Swift Binary Parsing](https://swiftpackageindex.com/apple/swift-binary-parsing).
Only the subset of ECMA-335 used by Windows Metadata is implemented, which saves
a lot of work.

Metadata files are parsed individually then indexed by the `MetadataDB` type to
resolve cross-file references.

## Code Generation

The plan is to generate headers that do not depend on the original Windows
headers. This is better than annotating the Windows headers with API Notes for a
few reasons:

- The Windows headers are hostile to modularity and pollute the global
  namespace. Including a single Windows header in C and C++ often pulls in the
  entire Windows API surface from transitive includes, which makes IDE
  completions useless.
- Unprojected and legacy symbols from the headers are hidden from consumers
- Changes can be made to the headers such as using strongly typed handles (based
  on `win32metadata`) instead of aliases for void pointers.
- APIs can be split into organised modules (e.g. `Win32Networking`,
  `Direct3D12`)
- API refinements that are not possible with API Notes can be made by generating
  Swift wrappers over the custom headers, such as moving out pointers into
  the return value.

C++ interop and particularly
[foreign reference types](https://www.swift.org/documentation/cxx-interop/#mapping-c-types-to-swift-reference-types)
will be used to implement the COM ABI (and WinRT which is based on COM). C APIs
will use standard C declarations.

The [`COMTest`](https://github.com/TwirlySeal/COMTest) demo shows what the
generated code will look like.
