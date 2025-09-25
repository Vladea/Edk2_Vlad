
	

//OperationRegion (RegionName, RegionSpace, Offset, Length)

//Field ( RegionName, AccessType, LockRule, UpdateRule ) {FieldUnitList}

  //              (RegionName, RegionSpace , Offset , Length)  
  OperationRegion (OPR1,       SystemMemory, 0x10000, 0x05  )
  Field (OPR1) {
    FLD1, 8,
    FLD2, 8,
    Offset (3),  // start the next field unit at byte offset 3.
    FLD3, 4,
    FLD4, 12,
  }
//
/*
------------------+---------------------------------------------+-----------------
_________ Offset__+____________________OPR1_____________________|_Offset __________
          0x10000 |                                             | 0x10005     
+-----------------+--------+--------+---------+----+------------+-----------------+
|                 |        |        |         |    |            |                 |
|  Other System   |  FLD1  |  FLD2  |  Empty  |FLD3|    FLD4    |  Other System   | 
|  Memory Region  |        |        |         |    |            |  Memory Region  |
|                 |        |        |         |    |            |                 |
+-----------------+--------+--------+---------+----+------------+-----------------+

                  | 8 bits | 8 bits | 8 bits  |4bits|  12 bits  |
*/



// Io OperationRegion Sample
  OperationRegion(DB)
