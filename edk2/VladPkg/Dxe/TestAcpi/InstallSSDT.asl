  Scope (\_SB)
  {
    Device (TEST)
    {
      Name (_HID, "ACPI0012")
      Name (_STR, Unicode ("Test ACPI Device"))
      Method (_STA, 0)
      {
        Return (0x0f)
      }
    }
  }