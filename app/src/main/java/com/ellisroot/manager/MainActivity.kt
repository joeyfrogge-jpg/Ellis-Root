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

private const val LINEAGE_GUIDE = "https://lineageos.github.io/lineage_wiki/devices/ellis/install/"
private const val LINEAGE_DOWNLOADS = "https://download.lineageos.org/devices/ellis"
private const val MAGISK_RELEASE = "https://github.com/topjohnwu/Magisk/releases/latest"
private const val WINDOWS_HELPER = "https://github.com/joeyfrogge-jpg/Ellis-Root/releases/latest/download/Ellis-Root-Windows.zip"

class MainActivity : ComponentActivity() {
 private val picker = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
  uri?.let { inspectFirmware(it) }
 }
 private var firmwareResult by mutableStateOf("No image selected.")
 private var savedRecord by mutableStateOf("")
 private var rootStatus by mutableStateOf(listOf("Root check" to "Checking…"))
 private var deviceStatus by mutableStateOf("Checking device identity…")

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
     val recognized = name.endsWith(".img", true) || name.endsWith(".zip", true)
     val message = "$name\nSHA-256: $hash\n" +
      if (recognized) "File type recognized. This does NOT prove the image matches the installed build."
      else "Select a raw .img or firmware .zip file."
     val previous = getPreferences(MODE_PRIVATE).getString("history", "").orEmpty()
     val history = (listOf("$name | $hash") + previous.lines().filter { it.isNotBlank() })
      .take(10).joinToString("\n")
     getPreferences(MODE_PRIVATE).edit().putString("history", history).apply()
     message to history
    }
    firmwareResult = result.first
    savedRecord = result.second
   } catch (e: Exception) {
    firmwareResult = "Image inspection failed: " + (e.message ?: e.javaClass.simpleName)
   }
  }
 }

 override fun onCreate(savedInstanceState: Bundle?) {
  super.onCreate(savedInstanceState)
  savedRecord = getPreferences(MODE_PRIVATE).getString("history", "No saved image inspections.").orEmpty()
  refreshDevice()
  setContent {
   EllisApp(
    deviceInfo(), deviceStatus, rootStatus, firmwareResult, savedRecord,
    onPick = { picker.launch(arrayOf("image/*", "application/zip", "application/octet-stream")) },
    onRefresh = { refreshDevice() },
    onSave = {
     val snapshot = "Saved device snapshot: " + Build.MODEL + " | " + Build.DEVICE + " | " + Build.FINGERPRINT
     getPreferences(MODE_PRIVATE).edit().putString("snapshot", snapshot).apply()
     savedRecord = snapshot + "\n" + savedRecord
    },
    onLineage = { openUrl(LINEAGE_GUIDE) },
    onDownloads = { openUrl(LINEAGE_DOWNLOADS) },
    onMagisk = { openUrl(MAGISK_RELEASE) },
    onWindows = { openUrl(WINDOWS_HELPER) }
   )
  }
 }

 private fun refreshDevice() {
  lifecycleScope.launch {
   val data = withContext(Dispatchers.IO) {
    val props = listOf("ro.product.model", "ro.product.vendor.model", "ro.product.odm.model", "ro.product.device", "ro.product.name", "ro.boot.hardware.sku")
     .associateWith { getProp(it) }
    val root = rootInfo()
    props to root
   }
   val modelValues = (listOf(Build.MODEL, Build.DEVICE, Build.PRODUCT) + data.first.values).joinToString(" ").uppercase()
   val supported = Regex("XT2163-(1|2|4|6|7)|XT2163DL").containsMatchIn(modelValues)
   val codenameValues = listOf(Build.DEVICE, Build.PRODUCT, data.first["ro.product.device"], data.first["ro.product.name"])
   val isEllis = codenameValues.any { it.orEmpty().contains("ellis", ignoreCase = true) }
   deviceStatus = when {
    !isEllis -> "STOP: this phone does not report the ELLIS codename."
    !supported -> "ELLIS detected, but exact XT2163 variant was not identified. Do not flash."
    else -> "ELLIS detected and a listed XT2163 variant appears present. Verify the exact model in About phone before proceeding."
   }
   rootStatus = data.second
  }
 }

 private fun getProp(name: String): String {
  return try {
   val p = Runtime.getRuntime().exec(arrayOf("sh", "-c", "getprop $name"))
   if (!p.waitFor(2, TimeUnit.SECONDS)) {
    p.destroyForcibly()
    "unavailable"
   } else p.inputStream.bufferedReader().readText().trim().ifBlank { "not reported" }
  } catch (_: Exception) { "unavailable" }
 }

 private fun deviceInfo() = listOf(
  "Manufacturer" to Build.MANUFACTURER,
  "Model" to Build.MODEL,
  "Device codename" to Build.DEVICE,
  "Product" to Build.PRODUCT,
  "Android" to (Build.VERSION.RELEASE + " (API " + Build.VERSION.SDK_INT + ")"),
  "Build fingerprint" to Build.FINGERPRINT,
  "Hardware" to Build.HARDWARE
 )

 private fun rootInfo(): List<Pair<String,String>> {
  val magisk = packageManager.getInstalledPackages(0).any {
   it.packageName in setOf("com.topjohnwu.magisk", "io.github.huskydg.magisk")
  }
  val lock = getProp("ro.boot.flash.locked")
  val bootState = getProp("ro.boot.vbmeta.device_state")
  val suPath = listOf("/system/bin/su", "/system/xbin/su", "/sbin/su")
   .firstOrNull { java.io.File(it).exists() }
  val command = try {
   val p = Runtime.getRuntime().exec(arrayOf("sh", "-c", "su -c id"))
   if (!p.waitFor(6, TimeUnit.SECONDS)) {
    p.destroyForcibly()
    "Not confirmed: superuser check timed out."
   } else {
    val out = p.inputStream.bufferedReader().readText()
    val err = p.errorStream.bufferedReader().readText()
    if (p.exitValue() == 0 && out.contains("uid=0")) "CONFIRMED: su returned uid=0."
    else "Not confirmed: su did not return uid=0. " + err
   }
  } catch (e: Exception) { "Not confirmed: " + e.javaClass.simpleName }
  return listOf(
   "Boot flash locked property" to lock,
   "Verified Boot state" to bootState,
   "Magisk app installed" to if (magisk) "Yes (not proof of root)" else "No",
   "su binary path" to (suPath ?: "Not found in common paths"),
   "Actual superuser test" to command
  )
 }

 private fun openUrl(url: String) {
  try { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
  catch (_: Exception) {}
 }
}

@Composable
private fun EllisApp(
 device: List<Pair<String,String>>,
 deviceStatus: String,
 root: List<Pair<String,String>>,
 firmware: String,
 history: String,
 onPick: () -> Unit,
 onRefresh: () -> Unit,
 onSave: () -> Unit,
 onLineage: () -> Unit,
 onDownloads: () -> Unit,
 onMagisk: () -> Unit,
 onWindows: () -> Unit
) {
 MaterialTheme(colorScheme = darkColorScheme(
  primary = androidx.compose.ui.graphics.Color(0xFFFF9B42),
  background = androidx.compose.ui.graphics.Color(0xFF101114),
  surface = androidx.compose.ui.graphics.Color(0xFF1B1D22)
 )) {
  Column(
   Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),
   verticalArrangement = Arrangement.spacedBy(12.dp)
  ) {
   Text("ELLIS ROOT", style = MaterialTheme.typography.headlineLarge, color = MaterialTheme.colorScheme.primary)
   Text("Rooting assistant for Motorola moto g pure (ELLIS)")
   Card {
    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
     Text("DEVICE CHECK", style = MaterialTheme.typography.titleMedium)
     Text(deviceStatus, style = MaterialTheme.typography.bodyMedium)
     device.forEach { (k,v) -> Text("$k: $v", style = MaterialTheme.typography.bodySmall) }
     Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
      Button(onClick = onRefresh) { Text("Refresh device & root status") }
      OutlinedButton(onClick = onSave) { Text("Save snapshot") }
     }
    }
   }
   Card {
    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
     Text("ROOT STATUS", style = MaterialTheme.typography.titleMedium)
     root.forEach { (k,v) -> Text("$k: $v", style = MaterialTheme.typography.bodySmall) }
     Text("Root is only confirmed when the superuser command returns uid=0. A Magisk icon by itself does not mean the phone is rooted.")
    }
   }
   Card {
    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
     Text("ROOT THE ELLIS DEVICE", style = MaterialTheme.typography.titleMedium)
     Text("The real flash/unlock operations must run over USB from a Windows PC. An APK on the target phone cannot reflash its own locked bootloader.")
     Button(onClick = onWindows, modifier = Modifier.fillMaxWidth()) { Text("Download Windows Root Assistant") }
     OutlinedButton(onClick = onLineage, modifier = Modifier.fillMaxWidth()) { Text("Open ELLIS unlock instructions") }
     OutlinedButton(onClick = onDownloads, modifier = Modifier.fillMaxWidth()) { Text("Open official ELLIS downloads") }
     OutlinedButton(onClick = onMagisk, modifier = Modifier.fillMaxWidth()) { Text("Open official Magisk release") }
     Text("The current LineageOS ELLIS guide says to use its device-specific patched lk.img on lk_a and lk_b. It specifically says not to use the normal Motorola unlock-code route for ELLIS. The Windows assistant follows that ELLIS-specific guide and stops if the model check fails.")
     Text("Unlocking may erase all personal data. The PC assistant backs up shared storage first, but it cannot copy private app data or guarantee an authenticator/cloud backup.")
    }
   }
   Card {
    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
     Text("IMAGE CHECK", style = MaterialTheme.typography.titleMedium)
     Text("Choose a raw image or firmware ZIP to calculate a SHA-256 checksum. A matching device/build must still be verified before flashing.")
     Button(onClick = onPick) { Text("Choose boot image or firmware") }
     Text(firmware, style = MaterialTheme.typography.bodySmall)
    }
   }
   Card {
    Column(Modifier.padding(14.dp)) {
     Text("LOCAL HISTORY", style = MaterialTheme.typography.titleMedium)
     Text(history, style = MaterialTheme.typography.bodySmall)
    }
   }
   Text("Never flash an image from another model or Android build. Stop on any tool error. Do not relock the bootloader after modifying partitions.")
  }
 }
}
