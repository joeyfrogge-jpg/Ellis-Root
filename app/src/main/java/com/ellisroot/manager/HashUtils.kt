package com.ellisroot.manager

import java.io.InputStream
import java.security.MessageDigest

object HashUtils {
 fun sha256(input: InputStream): String {
  val digest = MessageDigest.getInstance("SHA-256")
  val buffer = ByteArray(16 * 1024)
  while (true) {
   val count = input.read(buffer)
   if (count < 0) break
   if (count > 0) digest.update(buffer, 0, count)
  }
  return digest.digest().joinToString("") { "%02x".format(it) }
 }
}
