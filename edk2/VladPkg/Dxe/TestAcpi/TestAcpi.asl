/** @file

SPDX-License-Identifier: BSD-2-Clause-Patent

**/
DefinitionBlock ( // All Asl code need to be include in the DefinitonBlock, as a Variable List
  "TestAcpi.aml", // Aml file name, the output File Name
  "SSDT",         // Signature of the AML fail (can be SSDT or DSDT) (4-character string)
  2,              // ComplianceVersion, a value of 2 or greater enables 64-bit arthmetic; a value of 1 or less enables 32-bit arithmetic (8 bit unsigned integer)
  "VLAD",         // OEM ID        (6-character string)
  "ACPITRY",      // OEM Table ID  (8-character string)
  0x00000001      // OEM Revision  (32-bit number)
  )
{
  //Include("Name.asl")
  #include "AslName.asl"
  //#include "DeviceSample.asl"
  #include "Method.asl"
  #include "OperationRegion2Field.asl"
 //#include "Scope.asl"
  #include "DataOperator.asl"
  #include "InstallSSDT.asl"
}