#include <Uefi.h>
#include <Library/UefiLib.h>
#include <Library/UefiBootServicesTableLib.h>
#include <Library/ShellLib.h>
#include <Protocol/LoadedImage.h>
#include <Guid/GlobalVariable.h>
#include <Library/UefiRuntimeServicesTableLib.h>
#include <Library/MemoryAllocationLib.h>
#include <Library/PrintLib.h>
#include <Library/DevicePathLib.h>

/* UEFI-style function to find last occurrence of a character */
CHAR16 *StrRChr (const CHAR16 *str, CHAR16 c)
{
  CHAR16 *last = NULL;
  UINTN len = StrLen(str);
  
  for (UINTN i = 0; i <= len; i++) {
    if (str[i] == c) {
      last = (CHAR16 *)&str[i];
    }
  }
  return last;
}



EFI_STATUS
EFIAPI
BootOrderReadEntry (
  IN EFI_HANDLE        ImageHandle,
  IN EFI_SYSTEM_TABLE  *SystemTable
  )
{
  EFI_STATUS                  Status;
  UINT8                       *BootOrder = NULL;
  UINTN                       BootOrderSize = 0;
  UINT16                      *BootOrderList;
  UINTN                       BootOrderCount;
  UINTN                       Index;
  CHAR16                      BootOptionName[256];
  UINTN                       BootOptionNameSize;
  EFI_LOADED_IMAGE_PROTOCOL   *LoadedImage;
  CHAR16                      *FileName;

  // Gets the current application name
  Status = gBS->HandleProtocol(
                  ImageHandle,
                  &gEfiLoadedImageProtocolGuid,
                  (VOID **)&LoadedImage);

  if (!EFI_ERROR(Status)) {
    CHAR16 *PathStr = ConvertDevicePathToText(LoadedImage->FilePath, FALSE, FALSE);
    if (PathStr != NULL) {
      CHAR16 *LastSlash = StrRChr(PathStr, L'\\');
      if (LastSlash == NULL) {
        LastSlash = StrRChr(PathStr, L'/');
      }
      FileName = (LastSlash != NULL) ? LastSlash + 1 : L"BootOrderInfo";
      FreePool(PathStr);
    } else {
      FileName = L"BootOrderInfo";
    }
  } else {
    FileName = L"BootOrderInfo";
  }

  Print(L"%s - UEFI Boot Order Information\n\n", FileName);

  // get BootOrder Variable
  Status = gRT->GetVariable(
                  L"BootOrder",
                  &gEfiGlobalVariableGuid,
                  NULL,
                  &BootOrderSize,
                  NULL);
  if (Status == EFI_BUFFER_TOO_SMALL) {
    BootOrder = AllocatePool(BootOrderSize);
    if (BootOrder == NULL) {
      Print(L"Error: Failed to allocate memory\n");
      return EFI_OUT_OF_RESOURCES;
    }
    
    Status = gRT->GetVariable(
                    L"BootOrder",
                    &gEfiGlobalVariableGuid,
                    NULL,
                    &BootOrderSize,
                    BootOrder);
  }

  if (EFI_ERROR(Status)) {
    Print(L"Error: Failed to get BootOrder variable - %r\n", Status);
    if (BootOrder != NULL) {
      FreePool(BootOrder);
    }
    return Status;
  }

  BootOrderList = (UINT16 *)BootOrder;
  BootOrderCount = BootOrderSize / sizeof(UINT16);

  Print(L"Boot Order (Total %d entries):\n", BootOrderCount);
  Print(L"============================\n");

  for (Index = 0; Index < BootOrderCount; Index++) {
    UnicodeSPrint(
      BootOptionName,
      sizeof(BootOptionName),
      L"Boot%04x",
      BootOrderList[Index]);

    BootOptionNameSize = sizeof(BootOptionName);
    Status = gRT->GetVariable(
                    BootOptionName,
                    &gEfiGlobalVariableGuid,
                    NULL,
                    &BootOptionNameSize,
                    BootOptionName);

    if (!EFI_ERROR(Status)) {
      EFI_LOAD_OPTION *LoadOption = (EFI_LOAD_OPTION *)BootOptionName;
      CHAR16 *Description = (CHAR16 *)((UINT8 *)LoadOption + sizeof(EFI_LOAD_OPTION));
      
      Print(L"%2d. %s (Boot%04x)\n", 
            Index + 1, 
            Description, 
            BootOrderList[Index]);
    } else {
      Print(L"%2d. [Unknown Boot Option] (Boot%04x)\n", 
            Index + 1, 
            BootOrderList[Index]);
    }
  }

  if (BootOrder != NULL) {
    FreePool(BootOrder);
  }

  return EFI_SUCCESS;
}
