  Scope (\_SB) {
  /*
  Scope (Location) {ObjectList/TermList}
  Scope open and assigns a base name space scope to a collection of objects. All object names defined
within the scope are created to Location. Note that Location does not have to be below the surrounding
scope but can refer to any location with in the namespace The Scope term it self does not create objects,
but only locates objects within the name space; the actual objects are create by other ASL Terms.
  */
    Device (TEST)
    {
      Name (_HID, "ACPI0012")
      Name (_STR, Unicode ("Test ACPI Device"))
      Method (_STA, 0)
      {
        Return (0x0f)
      }
      #include "FibonacciArray.asl"
    }
  }  //Scope (_SB)