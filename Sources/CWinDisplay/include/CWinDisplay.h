// Windows SDK headers that the WinSDK Swift module may not expose:
// - Monitor Configuration API (dxva2): physical monitor handles and VCP read/write
// - SetupAPI: device interface and device registry key access
#ifndef CWINDISPLAY_H
#define CWINDISPLAY_H

#ifdef _WIN32
#include <windows.h>
#include <physicalmonitorenumerationapi.h>
#include <lowlevelmonitorconfigurationapi.h>
#include <setupapi.h>
#endif

#endif /* CWINDISPLAY_H */
