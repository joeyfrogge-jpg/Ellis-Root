package com.ellisroot.manager

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.documentfile.provider.DocumentFile
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.concurrent.TimeUnit

class MainActivity : ComponentActivity() {
 private val picker = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
  uri?.let { inspectFirmware(it) }
 }
 private var firmwareResult by mutableStateOf("No firmware file selected.")
 private var savedRecord by mutableStateOf("")
 private var rootStatus by mutableStateOf(listOf("Root check" to "Checking in background…"))

 private fun inspectFirmware(uri: Uri) {
  lifecycleScope.launch {
   try {
    val result = withContext(Dispatchers.IO) {
     try {
      contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
     } catch (_: Exception) {}
     val hash = contentResolver.openInputStream(uri)?.use { HashUtils.sha256(it) }
      ?: error("Could not open selected file")
     val name = DocumentFile.fromSingleUri(this@MainActivity, uri)?.name ?: "selected file"
     val recognized = name.endsWith(".img", true) || name.endsWith(".zip", true) || name.endsWith(".bin", true)
     val message = "$name\nSHA-256: $hash\n" +
      if (recognized) "File extension recognized only. Firmware/device compatibility is NOT established."
      else "Unknown file extension. No flashing or patching performed."
     val previous = getPreferences(MODE_PRIVATE).getString("history", "").orEmpty()
     val history = (listOf("$name | $hash") + previous.lines().filter { it.isNotBlank() })
      .take(10).joinToString("\n")
     getPreferences(MODE_PRIVATE).edit().putString("history", history).apply()
     message to history
    }
    firmwareResult = result.first
    savedRecord = result.second
   } catch (e: Exception) {
    firmwareResult = "File inspection failed: " + (e.message ?: e.javaClass.simpleName)
   }
  }
 }

 override fun onCreate(savedInstanceState: Bundle?) {
  super.onCreate(savedInstanceState)
  savedRecord = getPreferences(MODE_PRIVATE).getString("history", "No saved inspections.").orEmpty()
  setContent {
   EllisApp(
    deviceInfo(), rootStatus, firmwareResult, savedRecord,
    { picker.launch(arrayOf("*/*")) },
    {
     savedRecord = "Device snapshot saved: " + Build.MODEL + ", Android " + Build.VERSION.RELEASE
     getPreferences(MODE_PRIVATE).edit().putString("snapshot", savedRecord).apply()
    }
   )
  }
  lifecycleScope.launch {
   rootStatus = withContext(Dispatchers.IO) { rootInfo() }
  }
 }

 private fun deviceInfo() = listOf(
  "Manufacturer" to Build.MANUFACTURER,
  "Model" to Build.MODEL,
  "Codename" to Build.DEVICE,
  "Product" to Build.PRODUCT,
  "Android" to (Build.VERSION.RELEASE + " (API " + Build.VERSION.SDK_INT + ")"),
  "Build fingerprint" to Build.FINGERPRINT,
  "Hardware" to Build.HARDWARE,
  "Target check" to if (Build.DEVICE.equals("ellis", ignoreCase = true)) "ELLIS codename detected" else "This device does not report ELLIS; do not use Moto G Pure firmware."
 )

 private fun rootInfo(): List<Pair<String,String>> {
  val magisk = packageManager.getInstalledPackages(0).any {
   it.packageName in setOf("com.topjohnwu.magisk", "io.github.huskydg.magisk")
  }
  val suPath = listOf("/system/bin/su", "/system/xbin/su", "/sbin/su")
   .firstOrNull { java.io.File(it).exists() }
  val command = try {
   val process = Runtime.getRuntime().exec(arrayOf("sh", "-c", "su -c id"))
   if (!process.waitFor(6, TimeUnit.SECONDS)) {
    process.destroyForcibly()
    "Not confirmed: superuser check timed out."
   } else {
    val out = process.inputStream.bufferedReader().readText()
    val err = process.errorStream.bufferedReader().readText()
    if (process.exitValue() == 0 && out.contains("uid=0")) {
     "Confirmed: su returned uid=0."
    } else {
     "Not confirmed: su did not return uid=0. " + err
    }
   }
  } catch (e: Exception) {
   "Not confirmed: " + e.javaClass.simpleName
  }
  return listOf(
   "Magisk app detected" to if (magisk) "Yes (app presence only; not proof of root)" else "No",
   "su binary path" to (suPath ?: "Not found in common paths"),
   "Working superuser" to command
  )
 }
}

@Composable
private fun EllisApp(
 device: List<Pair<String,String>>,
 root: List<Pair<String,String>>,
 firmware: String,
 history: String,
 onPick: () -> Unit,
 onSave: () -> Unit
) {
 MaterialTheme(
  colorScheme = darkColorScheme(
   primary = androidx.compose.ui.graphics.Color(0xFFFF9B42),
   background = androidx.compose.ui.graphics.Color(0xFF101114),
   surface = androidx.compose.ui.graphics.Color(0xFF1B1D22)
  )
 ) {
  Column(
   Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),
   verticalArrangement = Arrangement.spacedBy(12.dp)
  ) {
   Text("ELLIS ROOT", style = MaterialTheme.typography.headlineLarge, color = MaterialTheme.colorScheme.primary)
   Text("Moto G Pure • Device diagnostics & guided root preparation")
   Card {
    Column(Modifier.padding(14.dp)) {
     Text("DEVICE INFORMATION", style = MaterialTheme.typography.titleMedium)
     device.forEach { (k,v) -> Text("$k: $v", style = MaterialTheme.typography.bodySmall) }
     Button(onClick = onSave) { Text("Save device snapshot") }
    }
   }
   Card {
    Column(Modifier.padding(14.dp)) {
     Text("ROOT STATUS", style = MaterialTheme.typography.titleMedium)
     root.forEach { (k,v) -> Text("$k: $v", style = MaterialTheme.typography.bodySmall) }
     Text("Magisk app presence alone is not root. Root is confirmed only when su returns uid=0.")
    }
   }
   Card {
    Column(Modifier.padding(14.dp)) {
     Text("FIRMWARE INSPECTION", style = MaterialTheme.typography.titleMedium)
     Text("Select a local firmware/image file to calculate SHA-256. A recognized extension does not prove that the file matches this phone.")
     Button(onClick = onPick) { Text("Choose firmware file") }
     Text(firmware, style = MaterialTheme.typography.bodySmall)
    }
   }
   Card {
    Column(Modifier.padding(14.dp)) {
     Text("ROOTING CHECKLIST", style = MaterialTheme.typography.titleMedium)
     Text("1. Confirm the exact XT2163 model/SKU and software build.\n2. Check Motorola's official bootloader eligibility process.\n3. Back up everything; bootloader unlocking usually factory-resets the phone.\n4. Obtain the stock firmware for this exact build.\n5. Follow the official Magisk instructions to patch the correct boot-related image.\n6. Keep the untouched original image.\n7. Only flash after independently verifying the model, build, partition and image hash.\n8. Reboot and verify su access here.")
     Text("This app does not bypass a locked bootloader, unlock a carrier-restricted phone, exploit Android, or flash partitions.")
    }
   }
   Card {
    Column(Modifier.padding(14.dp)) {
     Text("LOCAL HISTORY", style = MaterialTheme.typography.titleMedium)
     Text(history, style = MaterialTheme.typography.bodySmall)
    }
   }
   Text("Carrier/software channel and unlock eligibility are not reliably exposed through a universal Android API. Verify them with Motorola before taking action.")
  }
 }
}
