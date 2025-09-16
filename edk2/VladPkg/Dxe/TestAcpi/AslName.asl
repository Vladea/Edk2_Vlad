




  Name (OBJ0, 0xFA)                                         // Integer (DW or DD)
  Name (OBJ1, "Helloworld")                                 // String

  Name (BUF0, Buffer (3) {0x00, 0x01, 0x12})                // Buffer (Byte)
  Name (BUF1, Buffer () {0x00, 0x01, 0x02, 0x03})           // Buffer (auto init)

  Name (PKG1, Package (3) {0x1234, "Hello world", OBJ0})    // Package
  Name (PKG2, Package () {OBJ0, "Good bye"})                // Package (auto init)
  Name (PKG3, Package () {
          Package () {0x00, 0x01, 0x02},
          Package () {0x80, 0x86, 0xFF}
       })
  Name (PKG4, Package () {
    "ASL is fun",
    Package () {0xFF, 0xFE, 0xFD, 0xFC, 0xFB, 0xFA}
  })
  Name (PKG5, Package () {
    0x1002,
    Buffer () {0x01}
  })