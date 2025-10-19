#include <Uefi.h>
#include <Library/UefiLib.h>
#include <Library/IoLib.h>
#include <Library/DebugLib.h>
#include <Library/PrintLib.h>

EFI_STATUS
EFIAPI
UefiMain (
  IN EFI_HANDLE        ImageHandle,
  IN EFI_SYSTEM_TABLE  *SystemTable
  )
{
  UINT8   Index;
  UINT8   Data;
  Index   = 0;
  Data    = 0;

  Print(L"CMOS RAM Dump (Ports 0x70/0x71):\n");
  Print(L"Index: 00 01 02 03 04 05 06 07 08 09 0A 0B 0C 0D 0E 0F\n");
  Print(L"------------------------------------------------------\n");

  // Dump all CMOS RAM locations (0-127)
  for (Index = 0; Index < 128; Index++) {
    IoWrite8(0x70, (UINT8)(Index | 0x80));    // Disable NMI
    Data = IoRead8(0x71);

    if (Index % 16 == 0) {
      Print(L"0x%02X : ", Index);              // Print index at start of each line
    }
    Print(L"%02X ", Data);                     // Print data value
    if (Index % 16 == 15 || Index == 127) {
      Print(L"\n");                            // New line after 16 values
    }
  }
  Print(L"------------------------------------------------------\n");

  Print(L"CMOS Extend RAM Dump (Ports 0x72/0x73):\n");
  Print(L"Index: 00 01 02 03 04 05 06 07 08 09 0A 0B 0C 0D 0E 0F\n");
  Print(L"------------------------------------------------------\n");

  for (Index = 0; Index < 128; Index++) {
    IoWrite8(0x72, (UINT8)(Index | 0x80));    // Disable NMI
    Data = IoRead8(0x73);

    if (Index % 16 == 0) {
      Print(L"0x%02X : ", Index);              // Print index at start of each line
    }
    Print(L"%02X ", Data);                     // Print data value
    if (Index % 16 == 15 || Index == 127) {
      Print(L"\n");                            // New line after 16 values
    }
  }
  Print(L"------------------------------------------------------\n");

  return EFI_SUCCESS;
}
