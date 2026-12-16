package com.ellisroot.manager

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.ByteArrayInputStream

class PackageIdentityTest {
 @Test fun sha256OfEmptyFileIsKnownValue() {
  assertEquals(
   "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
   HashUtils.sha256(ByteArrayInputStream(byteArrayOf()))
  )
 }
 @Test fun sha256OfAbcIsKnownValue() {
  assertEquals(
   "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
   HashUtils.sha256(ByteArrayInputStream("abc".toByteArray()))
  )
 }
}
