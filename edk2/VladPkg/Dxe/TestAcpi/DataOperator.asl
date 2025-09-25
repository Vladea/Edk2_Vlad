  
  Scope(\_SB) { // Why Scope(\) has been ignored.
  //#define AAAA 1
    Device(MATH) {
      Name (_HID, "MAT0001")
      //Name (_ADR, 0)  // Address or HID is required by Device
      Name (INT1, 0x01)
      Name (INT2, 0x02)
      Name (INTT, 0xFF)
      Add (3, 5, Local0)                   // Local0 = 3+5
      And (0xF4, 0x36, Local0)             // Local0 = 0xF4 & 0x36
      Divide (100, 9, Local1, Local0)      // Loacl0 = 100 / 9 , local1 = 100 % 9
      Mod (100, 9, Local0)                 // Loacl0 = 100 % 9
      Multiply (34, 25, Local0)            // Local0 = 34 * 25
      Nor (0x34, 0xF8, Local0)             // Local0 = (~0x34) & (~0xF8)
      Not (0x00, Local0)                   // Local0 = (~0x00)
      Or (0x3F, 0xF4, Local0)              // Local0 = 0x3F / 0xF4
      ShiftLeft (3, 6, Local0)             // Local0 = 3 << 6
      Shiftright (0xF0, 6, Local2)         // Local2 = 0xF0 >> 6
      Subtract (100, 24, Local3)           // Local3 = 100 - 24
      Xor (0x3F, 0x90, Local4)             // Local4 = 0x3F ^ 0x90

      Store (LAnd(1, 0), Local5)           // Local5 = 1 & 0







    }
  }