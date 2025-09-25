
ASL 代码文件通过iasl compiler 生成aml字节码文件，每一个table就是一个asl文件，生成一个对应的aml文件包含在firmware中。

Grammar: 

ASL的表达式(Statement) 与声明对象 (Object)

  Object := ObjectType FixedList VariableList

  Operator  是 ACPI中规定的操作符，比如DefinitionBlock, Name，Method, Scope, 

  FixedList 是一组固定长度的变量，写法为(a,b,c)
    根据不同的Operator，有不同的长度，也可能为空，有时尾部的变量可以忽略(Default值生效)

  VariableList 是一组不定长度的变量，写法为{x,y,z}
    对于某些Operator,这里的变量(Argument)可以是嵌套的对象。

  Example:
  Operator (FixedVaribaleA, FixedVaribaleB, FixedVaribaleC) {
    VariableX,
    VariableY,
  }

  DefinitionBlock (
    AMLFileName,
    TableSignature,
    ComplianceRevision,
    OEMID,
    TableID,
    OEMRevision
  )
{
  //ASL code
}

  注意ComplianceRevision小于2时，NameSpace定义的Integer Object为32bit，反之则为64bit。

  Name : ASL 的变量
  Name可以用来定义Integer String, Buffer, Pakcage等对象。
  // ObjectName必须小于四个字母，可以用下划线开头。







OperationRegion and Fields : 

OperationRegion (RegionName, RegionSpace, Offset, Length)
Field ( RegionName, AccessType, LockRule, UpdateRule ) {FieldUnitList}

DefinitionBlock("", DSDT, 2, "", "", 0x1) {
                  (RegionName, RegionSpace , Offset , Length)  
  OperationRegion (OPR1,       SystemMemory, 0x10000, 0x05  )
  Field (OPR1) {
    FLD1, 8
    FLD2, 8
    Offset (3).  // start the next field unit at byte offset 3.
    FLD3, 4
    FLD4, 12
  }
}

_________ Offset__|____________________OPR1_____________________|_Offset __________
          0x10000 |                                             | 0x10005     
+-----------------+--------+--------+---------+----+------------+-----------------+
|                 |        |        |         |    |            |                 |
|  Other System   |  FLD1  |  FLD2  |  Empty  |FLD3|    FLD4    |  Other System   | 
|  Memory Region  |        |        |         |    |            |  Memory Region  |
|                 |        |        |         |    |            |                 |
+-----------------+--------+--------+---------+----+------------+-----------------+

                  | 8 bits | 8 bits | 8 bits  |4bits|  12 bits  |    








