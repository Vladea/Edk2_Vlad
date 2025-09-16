/** @file

SPDX-License-Identifier: BSD-2-Clause-Patent

**/
DefinitionBlock (
  "TestAcpi.aml", // Output File Name
  "SSDT",         // Signature
  2,              // Version
  "OEMID",        // OEM ID
  "OEMTABLE",     // OEM Table ID
  0x00000001      // OEM Revision
  )
{
  #include "AslName.asl"
  #include "OperationRegion2Field.asl"
  #include "InstallSSDT.asl"
}