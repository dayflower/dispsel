#!/usr/bin/env bash
#
# Generates THIRD-PARTY-NOTICES.txt for the Windows package.
#
# The Windows package bundles DLLs from the Swift runtime (see
# .github/scripts/package-windows.ps1), and dispsel.exe statically links
# Swift Argument Parser. This script downloads the license texts of those
# components at the versions used by CI and writes them into one file.
#
# Run it again when the Swift version in the workflows, the ICU version of
# swift-foundation-icu or the resolved Swift Argument Parser version changes:
#
#   .github/windows/generate-third-party-notices.sh
#
set -euo pipefail

# Swift version used by .github/workflows/ci.yml and release.yml
SWIFT_TAG="swift-6.4.4-RELEASE"
# ICU version of swift-foundation-icu at SWIFT_TAG
# (U_ICU_VERSION in icuSources/include/_foundation_unicode/uvernum.h)
ICU_VERSION="76.1"
ICU_TAG="release-76-1"
# Resolved version of swift-argument-parser
ARGUMENT_PARSER_VERSION="1.8.2"

OUTPUT="$(cd "$(dirname "$0")" && pwd)/THIRD-PARTY-NOTICES.txt"
RAW="https://raw.githubusercontent.com"

fetch() {
    curl -fsSL "$1"
}

section() {
    printf '\n\n'
    printf '%s\n' "================================================================================"
    printf '%s\n' "$1"
    printf '%s\n\n' "================================================================================"
}

{
    cat <<EOF
dispsel for Windows - Third-Party Notices
=========================================

dispsel itself is licensed under the terms in LICENSE. This package also
contains the following third-party components.

Swift standard library and runtime
  Files:   swiftCore.dll, swift_Concurrency.dll, swift_RegexParser.dll,
           swift_StringProcessing.dll, swiftCRT.dll, swiftObservation.dll,
           swiftSynchronization.dll, swiftWinSDK.dll
  Source:  https://github.com/swiftlang/swift (${SWIFT_TAG})
  License: Apache License 2.0 with Runtime Library Exception (section A)

Foundation
  Files:   Foundation.dll, FoundationEssentials.dll,
           FoundationInternationalization.dll
  Source:  https://github.com/swiftlang/swift-corelibs-foundation (${SWIFT_TAG})
           https://github.com/swiftlang/swift-foundation (${SWIFT_TAG})
  License: Apache License 2.0 with Runtime Library Exception (section A);
           NOTICE of swift-foundation (section B)

Dispatch
  Files:   dispatch.dll, swiftDispatch.dll, BlocksRuntime.dll
  Source:  https://github.com/swiftlang/swift-corelibs-libdispatch (${SWIFT_TAG})
  License: Apache License 2.0 with Runtime Library Exception (section A)

ICU (as packaged by swift-foundation-icu)
  Files:   _FoundationICU.dll
  Source:  https://github.com/swiftlang/swift-foundation-icu (${SWIFT_TAG}),
           based on ICU ${ICU_VERSION} (https://github.com/unicode-org/icu)
  License: Swift packaging: Apache License 2.0 with Runtime Library Exception
           (section A); ICU: Unicode License V3 and the other terms in the
           ICU license (section C)

Swift Argument Parser
  Files:   statically linked into dispsel.exe
  Source:  https://github.com/apple/swift-argument-parser (${ARGUMENT_PARSER_VERSION})
  License: Apache License 2.0 with Runtime Library Exception (section A)

Microsoft Visual C++ Runtime
  Files:   VCRUNTIME140.dll, VCRUNTIME140_1.dll, MSVCP140.dll
  Source:  Microsoft Visual C++ Redistributable, as shipped with the Swift
           runtime for Windows
  License: Microsoft Visual Studio license terms (Distributable Code)
EOF

    section "A. Apache License 2.0 with Runtime Library Exception
   (Swift, swift-corelibs-foundation, swift-foundation,
    swift-corelibs-libdispatch, swift-foundation-icu, swift-argument-parser;
    the license texts of these projects differ only in whitespace)"
    fetch "${RAW}/swiftlang/swift/${SWIFT_TAG}/LICENSE.txt"

    section "B. NOTICE of swift-foundation"
    fetch "${RAW}/swiftlang/swift-foundation/${SWIFT_TAG}/NOTICE.txt"

    section "C. ICU License (ICU ${ICU_VERSION})"
    fetch "${RAW}/unicode-org/icu/${ICU_TAG}/LICENSE"
} > "${OUTPUT}"

echo "Wrote ${OUTPUT}"
