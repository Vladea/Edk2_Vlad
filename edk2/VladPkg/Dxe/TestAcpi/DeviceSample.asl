#ifndef _PCI0_
#define _PCI0_
Device (PCI0)
{
  // Name (_HID,EISAID ("PNP0A08"))            // PCI Express Bus
  //   // _HID : 
  // Name (_CID,EISAID ("PNP0A03"))
  //   // _CID : 
  // Name (_UID,0x00)
    // _UID : 
  //Name (_ADR, 0x00000000)                  // HW:dev#, LW:fnct#=0
    // _ADR :

  // Method (_TMD, 1) {
  //       //Name, Arg num.
    
  // }

  // Method (_STA, 0) {
  //   // CreateWordField (CRES, ^WBS._LEN, BLEN)
  //   // IF (LNotEqual (BLEN, 0)) {
  //     Return (0x0F)
  // //   } Else {
  // //     Return (0x0)
  // //   }
  //  }
}
#endif