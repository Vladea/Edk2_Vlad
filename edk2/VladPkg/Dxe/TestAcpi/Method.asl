/*
Method (MethodName, NumArgs, SerializeRule, SyncLevelm ReturnType)

  MethodName: Evaluated as a Namestring data type

  NumArgs: Optional and is the required number of argments to be passed to the method, evaluated as an Integer data type.
          If not specified the default is zero arguments. Up to 7 arguments may be passed to a method. 
          These arguments may be referenced from with in the method as Arg0 through Arg6

  SerializeRule: Optional and is a flag that defines whether the method is serialized or not
                and is one of the following:   Serialized  or  NotSerialized.
                A method that is serialized cannot be reentered by additional threads. 
                If not specified, the default is NotSerialized

  SyncLevel: Optional and specifies the synchonization level for the method (0-15).
           If not specified, the default sync level is zero

  ReturnType: Optional and Specifies the type(s) of the object(s) returned by the method.
            If the method does not return an object, then nothing is specified  or UnknownObject is specified.
            To specify a signal return type, simply use the ObjectType Keyword (e.g. IntObj, PkgObj).
            To specify mutiple possible return types, enclose the comma-speparated ObjectTypeKeywords with braces.
            For example : {IntObj, BuffObj}.

  ParameterTypes: Optional and specifies the type of the method parameters. It is a comma-separated, variable-length list of the expected object
                type or types for each of the method parameters, 
*/


Method (TMED, 2) {
  // Arg0 , Arg1 : 2 arguments is allowed as method define
  Store (Arg0, Local0)
  Store (Arg1, Local1)
  Add (Local0, Local1, Local0)
  // Local0 - Local7  : Local variable
  
  Return (Local0) // Return can be used.

}
Name (TOOS, 0xFF)       //
Name (TMPD, 0)          //  <--- The Globals Variables
                        //
Method (IFES, 0) {
                        //  N O T I C E :
  //Name (TOOS, 0xFF)   // should not make a caretion of named objects within a method as it is highly ineffecient , 
  //Name (TMPD, 0)      // use globals or method variables instead.

  Store (TMED(4, 5), TMPD)
  Store ("WDNMD", Local7)
  If (LEqual (Local7, "Mircosoft Windows NT")) {
    Store (3, TOOS)
  } ElseIf (LEqual (Local7, "Mircosoft Windows")) {
    Store (1, TOOS)
  } ElseIf (LEqual (Local7, "Mircosoft WindowsME:Millennium Edittion")) {
    Store (2, TOOS)
  } Else {
    Decrement (TOOS)
  }
}

  // Switch, Case, Default Sample
Method (SWCH, 2) {  //Method Argument Must be used or complaier may notice that Method Argument is never used
  Switch (Arg0) {    // Serialized ? used by switch
    Case (0) {
      Switch (Arg1) {
        Case (0) {
          Return (Buffer() {0x1F})
        }
        Case (1) {
          Return (Buffer() {0x1F})
        }
      }
      Return (Buffer() {0x7F})
    }
    Case (1) {
      Return (Zero)
    }
    Case (2) {
      Return (Buffer() {0x00e})
    }
    Default {
      // _Some fuction code 
    }
  }
}

  // While, Break, Continue Sample

While (LEqual (Local0, 45)) {
  If (Mod (Local0, 4)){
    Break
  }
  If (Mod (Local0, 5)){
    Continue
  }
  // __ Some Function __
}