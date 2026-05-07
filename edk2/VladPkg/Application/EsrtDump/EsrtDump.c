/** @file
  UEFI Application to dump ESRT (EFI System Resource Table) information.

  Copyright (c) 2026, Vlad Personal. All rights reserved.<BR>
  SPDX-License-Identifier: BSD-2-Clause-Patent
**/

#include <Uefi.h>
#include <Library/UefiLib.h>
#include <Library/PrintLib.h>
#include <Library/UefiBootServicesTableLib.h>
#include <Library/UefiApplicationEntryPoint.h>
#include <Guid/SystemResourceTable.h>
#include <Library/BaseMemoryLib.h>

EFI_GUID  gElanTouchpadGuid   = {0xEDCA50A1, 0x54A9, 0x4215, {0x98, 0x1F, 0xE1, 0x65, 0xF7, 0xCE, 0x6D, 0xB3}};
EFI_GUID  gSynaTouchpadGuid   = {0xC83340D8, 0x1600, 0x4485, {0x84, 0x48, 0x5A, 0x3C, 0x97, 0xBD, 0xC1, 0x1F}};
EFI_GUID  gGoodTouchpadGuid   = {0x3B3CCC27, 0x7D0F, 0x4935, {0x87, 0x8C, 0x93, 0x6C, 0xD7, 0x59, 0xF5, 0xDC}};
EFI_GUID  gFocaTouchpadGuid   = {0x7B3FDEC4, 0x0EE3, 0x4ab7, {0xB2, 0xE9, 0x70, 0xFD, 0x6D, 0xAB, 0xEC, 0xDE}};

CONST CHAR16*
GetTouchpadVendorName (
  IN EFI_GUID  *Guid
  )
{
  if (CompareGuid (Guid, &gElanTouchpadGuid)) {
    return L"ELAN";
  }
  if (CompareGuid (Guid, &gSynaTouchpadGuid)) {
    return L"SYNA";
  }
  if (CompareGuid (Guid, &gGoodTouchpadGuid)) {
    return L"GOOD";
  }
  if (CompareGuid (Guid, &gFocaTouchpadGuid)) {
    return L"FOCA";
  }
  return NULL;
}

/**
  Print a GUID in a readable format.
**/
VOID
PrintGuid (
  IN EFI_GUID *Guid
  )
{
  Print (L"%g", Guid);
}

/**
  Main entry point for the application.
**/
EFI_STATUS
EFIAPI
EsrtDumpEntry (
  IN EFI_HANDLE        ImageHandle,
  IN EFI_SYSTEM_TABLE  *SystemTable
  )
{
  EFI_STATUS                   Status;
  UINTN                        Index;
  EFI_CONFIGURATION_TABLE      *ConfigEntry;
  EFI_SYSTEM_RESOURCE_TABLE    *Esrt;
  EFI_SYSTEM_RESOURCE_ENTRY    *Entry;

  Status = EFI_SUCCESS; 

  // Initialize UEFI libraries (if needed)
  // PrintLib and others are automatically initialized via constructor.

  Print (L"ESRT Dump Utility\n");
  Print (L"=================\n\n");

  // Search for the ESRT in the system configuration table
  for (Index = 0; Index < SystemTable->NumberOfTableEntries; Index++) {
    ConfigEntry = &SystemTable->ConfigurationTable[Index];
    if (CompareGuid (&ConfigEntry->VendorGuid, &gEfiSystemResourceTableGuid)) {
      Esrt = (EFI_SYSTEM_RESOURCE_TABLE *)ConfigEntry->VendorTable;
      break;
    }
  }

  if (Index >= SystemTable->NumberOfTableEntries) {
    Print (L"ERROR: ESRT not found in system configuration table!\n");
    return EFI_NOT_FOUND;
  }

  // Print ESRT header
  Print (L"ESRT Header:\n");
  Print (L"  Firmware Resource Count     : %d\n", Esrt->FwResourceCount);
  Print (L"  Firmware Resource Count Max : %d\n", Esrt->FwResourceCountMax);
  Print (L"  Firmware Resource Version   : 0x%08x\n", Esrt->FwResourceVersion);
  Print (L"\n");

  // Check if there are any entries
  if (Esrt->FwResourceCount == 0) {
    Print (L"No ESRT entries found.\n");
    return EFI_SUCCESS;
  }

  // Pointer to the first entry (entries are packed immediately after the header)
  Entry = (EFI_SYSTEM_RESOURCE_ENTRY *)((UINT8 *)Esrt + sizeof(EFI_SYSTEM_RESOURCE_TABLE));

  // Print each entry
  Print (L"ESRT Entries:\n");
  for (Index = 0; Index < Esrt->FwResourceCount; Index++) {
    Print (L"  Entry %d:\n", Index);
    Print (L"    FwClass                  : ");
    PrintGuid (&Entry->FwClass);
    CONST CHAR16 *VendorName = GetTouchpadVendorName (&Entry->FwClass);
    if (VendorName != NULL) {
      Print (L"      ##  TouchPad Vendor : (%s)", VendorName);
    }
    Print (L"\n");
    Print (L"    FwType                   : 0x%08x (%a)\n", Entry->FwType,
           Entry->FwType == ESRT_FW_TYPE_SYSTEMFIRMWARE ? "System Firmware" :
           Entry->FwType == ESRT_FW_TYPE_DEVICEFIRMWARE ? "Device Firmware" :
           Entry->FwType == ESRT_FW_TYPE_UEFIDRIVER    ? "UEFI Driver"      : "Unknown");
    Print (L"    FwVersion                : 0x%08x (%d)\n", Entry->FwVersion, Entry->FwVersion);
    Print (L"    LowestSupportedFwVersion : 0x%08x (%d)\n", Entry->LowestSupportedFwVersion, Entry->LowestSupportedFwVersion);
    Print (L"    CapsuleFlags             : 0x%08x\n", Entry->CapsuleFlags);
    Print (L"    LastAttemptVersion       : 0x%08x (%d)\n", Entry->LastAttemptVersion, Entry->LastAttemptVersion);
    Print (L"    LastAttemptStatus        : 0x%08x", Entry->LastAttemptStatus);
    // Print a friendly status string if it's a known value (optional)
    switch (Entry->LastAttemptStatus) {
    case LAST_ATTEMPT_STATUS_SUCCESS:
      Print (L" (Success)");
      break;
    case LAST_ATTEMPT_STATUS_ERROR_UNSUCCESSFUL:
      Print (L" (Unsuccessful)");
      break;
    case LAST_ATTEMPT_STATUS_ERROR_INSUFFICIENT_RESOURCES:
      Print (L" (Insufficient Resources)");
      break;
    case LAST_ATTEMPT_STATUS_ERROR_INCORRECT_VERSION:
      Print (L" (Incorrect Version)");
      break;
    case LAST_ATTEMPT_STATUS_ERROR_INVALID_FORMAT:
      Print (L" (Invalid Format)");
      break;
    case LAST_ATTEMPT_STATUS_ERROR_AUTH_ERROR:
      Print (L" (Authentication Error)");
      break;
    case LAST_ATTEMPT_STATUS_ERROR_PWR_EVT_AC:
      Print (L" (AC Power Event)");
      break;
    case LAST_ATTEMPT_STATUS_ERROR_PWR_EVT_BATT:
      Print (L" (Battery Power Event)");
      break;
    default:
      break;
    }
    Print (L"\n\n");

    // Move to next entry
    Entry++;
  }

  return EFI_SUCCESS;
}